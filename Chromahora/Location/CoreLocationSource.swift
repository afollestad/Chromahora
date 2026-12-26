//
//  CoreLocationSource.swift
//  Chromahora
//

import CoreLocation

/// CoreLocation's live updates, under a When In Use service session, which shows the
/// permission prompt the first time. The app's source only: a widget can't show the prompt, and
/// Apple documents widget location through `CLLocationManager` instead.
struct CoreLocationSource: LocationSource {
    var isDenied: Bool {
        [.denied, .restricted].contains(CLLocationManager().authorizationStatus)
    }

    func updates() -> AsyncStream<LocationUpdate> {
        AsyncStream { continuation in
            let task = Task {
                // Held for as long as updates are wanted.
                let session = CLServiceSession(authorization: .whenInUse)
                do {
                    for try await update in CLLocationUpdate.liveUpdates() {
                        continuation.yield(LocationUpdate(update))
                    }
                } catch {
                    // The stream ends either way.
                }
                session.invalidate()
                continuation.finish()
            }
            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }
}

extension CoreLocationSource {
    /// Yields each time the app's location permission changes. Settings can change it beside the
    /// app on an iPad, or on the phone for the watch, and the app never leaves the screen, so
    /// nothing else tells it to look again.
    static func permissionChanges() -> AsyncStream<Void> {
        let (changes, continuation) = AsyncStream<Void>.makeStream()
        let observer = PermissionObserver(continuation: continuation)
        // Holds the observer, and its manager, until the listener stops.
        continuation.onTermination = { _ in
            Task { @MainActor in
                observer.stop()
            }
        }
        return changes
    }
}

private final class PermissionObserver: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private let continuation: AsyncStream<Void>.Continuation
    /// CoreLocation also reports the status once at the start, and again when only the accuracy changes.
    private var status: CLAuthorizationStatus

    init(continuation: AsyncStream<Void>.Continuation) {
        self.continuation = continuation
        status = manager.authorizationStatus
        super.init()
        manager.delegate = self
    }

    func stop() {
        manager.delegate = nil
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if manager.authorizationStatus != status {
            status = manager.authorizationStatus
            continuation.yield()
        }
    }
}

private extension LocationUpdate {
    init(_ update: CLLocationUpdate) {
        if update.authorizationDenied || update.authorizationDeniedGlobally || update.authorizationRestricted {
            self = .denied
        } else if update.authorizationRequestInProgress {
            self = .awaitingPermission
        } else if let location = update.location {
            self = .fix(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude, takenAt: location.timestamp)
        } else {
            self = .noFix
        }
    }
}
