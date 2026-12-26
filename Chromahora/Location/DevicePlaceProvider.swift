//
//  DevicePlaceProvider.swift
//  Chromahora
//

import CoreLocation
import Foundation

/// What a location source reports, reduced to what placing the device needs.
nonisolated enum LocationUpdate: Equatable, Sendable {
    /// The permission prompt is up, which can take as long as the person likes.
    case awaitingPermission
    /// Location is off for the app or the device.
    case denied
    /// Permission is settled, but there's no fix yet.
    case noFix
    /// A fix, and when it was taken, which a cached one reports as earlier than now.
    case fix(latitude: Double, longitude: Double, takenAt: Date = .now)
}

/// Where location updates come from. A protocol so tests can script them.
protocol LocationSource {
    /// Whether location is off for the app or the device, known without waiting on an update.
    var isDenied: Bool { get }

    /// Ends when the caller stops listening.
    func updates() -> AsyncStream<LocationUpdate>
}

/// Places the device by its location, asking for When In Use permission the first time.
///
/// Without a fix, it falls back to the last fix taken in the same time zone, then to the
/// time zone's city. Fixes from another zone are skipped, since `tz` windowing would
/// then describe a day that isn't the one on the device's clock. Denied location forgets the
/// last fix and its town, since a place the person has since withheld mustn't go on standing in
/// for the device, nor on to the services asked about it.
struct DevicePlaceProvider: PlaceProvider {
    /// Once permission is settled, how long the app waits for a fix before falling back.
    static let fixTimeout: Duration = .seconds(10)
    /// A fix taken longer ago than this waits for a newer one, as it could be from before a
    /// flight. CoreLocation's approximate ones, which the app asks for, can be 20 minutes old
    /// with no newer one on its way.
    private nonisolated static let freshness: TimeInterval = 25 * 60
    /// A fix nearer than this to the stored place keeps it. Every fix lies within 7.9 km of its
    /// cell's center, so a couple of km more stops a fix wavering over an edge or corner from
    /// swapping places, which reloads the day and spends a forecast request. It shifts sun times
    /// by about a minute, even at 60° N in June.
    static let moveThreshold: CLLocationDistance = 10_000

    private static let storageKey = "lastDevicePlace"

    /// A device fix, the zone the device was in when it was taken, and when that was. Nil for
    /// a fix stored before times were, which any new fix may replace.
    private struct StoredFix: Codable {
        let place: Place
        let timeZone: String
        var takenAt: Date?
    }

    /// What asking the source came to.
    private enum Outcome {
        case fix(CLLocation)
        case denied
        /// No fix in time, or the source ended without one.
        case none
    }

    var source: any LocationSource
    var fallback: any PlaceProvider = TimeZonePlaceProvider()
    /// Shared with the widgets, so the app and they start from the last fix either took.
    var defaults: UserDefaults = AppGroup.defaults
    /// Once permission is settled, how long to wait for a fix. A widget waits less than the app,
    /// since its reload runs on a time budget and the stored fix answers just as well.
    var timeout: Duration = Self.fixTimeout
    /// Waits out `timeout`, and tests replace it so they never wait for real.
    var sleep: @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }

    nonisolated static func isFresh(_ takenAt: Date) -> Bool {
        abs(takenAt.timeIntervalSinceNow) < freshness
    }

    /// Where the last fix put the device, whatever zone it was in.
    static func lastFixPlace(in defaults: UserDefaults) -> Place? {
        storedFix(in: defaults)?.place
    }

    func lastKnownPlace(in timeZone: TimeZone) -> Place? {
        forgetIfDenied()
        return storedFix(in: timeZone)?.place ?? fallback.lastKnownPlace(in: timeZone)
    }

    @discardableResult
    func forgetIfDenied() -> Bool {
        guard source.isDenied else {
            return false
        }
        forget()
        return true
    }

    func currentPlace(in timeZone: TimeZone) async throws -> Place {
        let outcome = await fix()
        if case .denied = outcome {
            forget()
        }
        // A cancelled wait isn't an answer: its fix could be stored under a zone the device has
        // left, and the fallback could replace a device place.
        try Task.checkCancellation()
        switch outcome {
        case .fix(let fix) where !Self.isFresh(fix.timestamp) && hasChangedZone(to: timeZone):
            return try await fallback.currentPlace(in: timeZone)
        case .fix(let fix):
            let stored = storedFix(in: timeZone)
            // A widget's fix can come from CoreLocation's cache, older than one the app has since
            // stored, and an older fix never replaces a newer one. A stored time later than now
            // came from a clock since set back, so it says nothing.
            if let stored, let takenAt = stored.takenAt, takenAt <= .now, fix.timestamp < takenAt {
                return stored.place
            }
            // Measured from the stored place's center, not the last fix, so small moves can't add up.
            if let stored, CLLocation(latitude: stored.place.latitude, longitude: stored.place.longitude).distance(from: fix) < Self.moveThreshold {
                // Noted as newer, so an older fix from elsewhere can't replace it after.
                store(stored.place, takenAt: fix.timestamp, in: timeZone)
                return stored.place
            }
            let place = Place(latitude: fix.coordinate.latitude, longitude: fix.coordinate.longitude, source: .device)
            store(place, takenAt: fix.timestamp, in: timeZone)
            return place
        case .denied:
            return try await fallback.currentPlace(in: timeZone)
        case .none:
            if let stored = storedFix(in: timeZone) {
                return stored.place
            }
            return try await fallback.currentPlace(in: timeZone)
        }
    }

    #if DEBUG
    /// Drops the stored fix and its town, for the debug drawer.
    func forgetLastFix() {
        forget()
    }
    #endif

    /// The first fresh fix, unrounded, with the time it was taken, or whether permission is denied.
    /// If none arrives within `timeout` of permission settling, the last old one, or none.
    private func fix() async -> Outcome {
        let (settled, settle) = AsyncStream<Void>.makeStream()
        let updates = source.updates()
        return await withTaskGroup(of: Outcome.self) { group in
            group.addTask {
                var oldFix = Outcome.none
                for await update in updates {
                    switch update {
                    case .awaitingPermission:
                        continue
                    case .denied:
                        return .denied
                    case .noFix:
                        settle.yield()
                    case let .fix(latitude, longitude, takenAt):
                        let fix = Outcome.fix(CLLocation(
                            coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude),
                            altitude: 0,
                            horizontalAccuracy: 0,
                            verticalAccuracy: -1,
                            timestamp: takenAt
                        ))
                        if Self.isFresh(takenAt) {
                            return fix
                        }
                        oldFix = fix
                        settle.yield()
                    }
                }
                return oldFix
            }
            group.addTask { [sleep, timeout] in
                // Only a settled permission starts the clock, so a slow answer to the prompt isn't a timeout.
                for await _ in settled {
                    try? await sleep(timeout)
                    return .none
                }
                return .none
            }
            let first = await group.next() ?? .none
            group.cancelAll()
            settle.finish()
            // The timeout leaves the listener holding any old fix, which it returns once cancelled.
            if case .none = first {
                return await group.next() ?? .none
            }
            return first
        }
    }

    /// Whether the device was in another zone when the stored fix was taken.
    private func hasChangedZone(to timeZone: TimeZone) -> Bool {
        Self.storedFix(in: defaults).map { $0.timeZone != timeZone.identifier } ?? false
    }

    private func storedFix(in timeZone: TimeZone) -> StoredFix? {
        Self.storedFix(in: defaults).flatMap { $0.timeZone == timeZone.identifier ? $0 : nil }
    }

    private static func storedFix(in defaults: UserDefaults) -> StoredFix? {
        defaults.data(forKey: storageKey).flatMap { try? JSONDecoder().decode(StoredFix.self, from: $0) }
    }

    private func store(_ place: Place, takenAt: Date, in timeZone: TimeZone) {
        if let data = try? JSONEncoder().encode(StoredFix(place: place, timeZone: timeZone.identifier, takenAt: takenAt)) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }

    private func forget() {
        defaults.removeObject(forKey: Self.storageKey)
        StoredPlaceName.remove(from: defaults)
    }
}
