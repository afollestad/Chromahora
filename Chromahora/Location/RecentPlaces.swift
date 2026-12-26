//
//  RecentPlaces.swift
//  Chromahora
//

import Foundation
import Observation

/// The last few places the person chose, newest first, which the location sheet lists. They stay
/// on the device, with coordinates rounded like every place's. Built once and shared by every
/// window, so a place chosen in one is listed in the others.
@Observable
final class RecentPlaces {
    /// Enough to hop between a trip's spots without scrolling the sheet, and few enough that
    /// `ForecastCache` keeps a forecast for each beside the device's.
    static let capacity = 5

    private static let storageKey = "recentPlaces"
    private static let isClearingKey = "isClearingRecentPlaces"

    private(set) var places: [Place]
    private let defaults: UserDefaults?
    /// Deletes the sun times and forecasts cached for any place but these. Any other cache kept by
    /// place belongs here too.
    private let clearCaches: ([Place]) async -> Void
    /// Every open window's store. Weak, so a closed window's place isn't kept.
    private let stores = NSHashTable<SolarDayStore>.weakObjects()
    /// Whether a clear may have left something: a place on screen, or one a request was still out
    /// for. Stored, since the app can close before `finishClearing()`.
    private var isClearing: Bool {
        didSet {
            defaults?.set(isClearing, forKey: Self.isClearingKey)
        }
    }

    /// Nil `defaults` keeps them only in memory, for previews and snapshots.
    init(
        defaults: UserDefaults? = .standard,
        places: [Place] = [],
        clearCaches: @escaping ([Place]) async -> Void = { _ in }
    ) {
        self.defaults = defaults
        self.clearCaches = clearCaches
        let stored = defaults?.data(forKey: Self.storageKey).flatMap { try? JSONDecoder().decode([Place].self, from: $0) }
        self.places = stored ?? places
        isClearing = defaults?.bool(forKey: Self.isClearingKey) ?? false
    }

    /// Puts `place` first, moving it up if it's listed already, and lets the oldest go past
    /// `capacity`. Only chosen places are kept, since the device's is always in the sheet.
    func add(_ place: Place) {
        guard case .chosen = place.source else {
            return
        }
        places.removeAll { $0 == place }
        places.insert(place, at: 0)
        places.removeLast(max(0, places.count - Self.capacity))
        save()
    }

    /// Forgets every place, and what's cached for all but those in use, which would still say where
    /// the person looked.
    func clear() {
        places = []
        save()
        isClearing = true
        clearCachesOfOthers()
    }

    /// Deletes what the last `clear()` had to keep. Call it whenever a window's place changes, since
    /// the list may be empty by then, with no Clear in the sheet to do it.
    func finishClearing() {
        guard isClearing else {
            return
        }
        isClearing = placesInUse.contains { place in
            if case .chosen = place.source { !places.contains(place) } else { false }
        }
        clearCachesOfOthers()
    }

    /// Keeps what's cached for the places `store` shows whenever others' is deleted. On launch, this
    /// finishes a clear the app closed on.
    func follow(_ store: SolarDayStore) {
        stores.add(store)
        finishClearing()
    }

    private var placesInUse: [Place] {
        stores.allObjects.flatMap(\.placesInUse)
    }

    /// Deletes what's cached for every place but the listed ones and those in use.
    func clearCachesOfOthers() {
        let kept = placesInUse + places
        Task {
            await clearCaches(kept)
        }
    }

    private func save() {
        guard let defaults else {
            return
        }
        if places.isEmpty {
            defaults.removeObject(forKey: Self.storageKey)
        } else if let data = try? JSONEncoder().encode(places) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}
