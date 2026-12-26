//
//  DebugPlaceProvider.swift
//  Chromahora
//

#if DEBUG
import Foundation

/// Wraps the app's place provider so the debug drawer's place override wins.
struct DebugPlaceProvider: PlaceProvider {
    let base: any PlaceProvider
    let settings: DebugSettings

    func lastKnownPlace(in timeZone: TimeZone) -> Place? {
        settings.placeOverride ?? base.lastKnownPlace(in: timeZone)
    }

    func forgetIfDenied() -> Bool {
        base.forgetIfDenied()
    }

    func currentPlace(in timeZone: TimeZone) async throws -> Place {
        if let place = settings.placeOverride {
            return place
        }
        return try await base.currentPlace(in: timeZone)
    }
}

/// Wraps the app's place search so a place pinned with its town never waits on Apple Maps for it.
private struct DebugPlaceSearch: PlaceSearch {
    let base: any PlaceSearch
    let settings: DebugSettings

    func suggestions(for query: String) async throws -> [PlaceSuggestion] {
        try await base.suggestions(for: query)
    }

    func place(for suggestion: PlaceSuggestion) async throws -> Place {
        try await base.place(for: suggestion)
    }

    func townName(of place: Place) async throws -> String? {
        if let town = settings.placeOverrideTown, place == settings.placeOverride {
            return town
        }
        return try await base.townName(of: place)
    }
}

extension PlaceNames {
    /// Keeps a pinned place's town in memory. Pinned where the last fix lies, the shared defaults
    /// would show the device's own town instead, or keep the pinned one past the launch.
    convenience init(search: any PlaceSearch, settings: DebugSettings) {
        self.init(
            search: DebugPlaceSearch(base: search, settings: settings),
            defaults: settings.placeOverride == nil ? AppGroup.defaults : nil
        )
    }
}
#endif
