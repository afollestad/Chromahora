//
//  WeatherStore.swift
//  Chromahora
//

import Foundation
import Observation

/// Loads the forecast for the current place, for every day it reaches.
///
/// Weather only adds to the timeline, so a failure, including a spent quota, keeps what's
/// shown and never reaches the screen. Days and sun times load separately, in `SolarDayStore`.
@Observable
final class WeatherStore {
    /// What restarts a view's load: a finished location lookup, which choosing a place counts as,
    /// or a reload.
    struct Trigger: Hashable {
        let locatedCount: Int
        let reloadCount: Int
    }

    /// How often a forecast left on screen loads again. A little past the throttle's interval, or a
    /// load that comes on time could find it a moment short of open and wait another.
    static let refreshInterval: Duration = .seconds(ThrottledWeatherProvider.minimumInterval + 60)

    /// Every spell and hour in the forecast, which the timeline and the day's details filter to
    /// their day. Read through `spells(at:now:)` and `hours(at:now:)`, which check it may show.
    private var shown: ForecastRecord.Answer?
    /// Where `shown` is for.
    private var place: Place?

    private let provider: any WeatherProvider

    init(provider: any WeatherProvider) {
        self.provider = provider
    }

    /// The spells to show at `place`, the place of the day on screen.
    func spells(at place: Place?, now: Date) -> [WeatherSpell] {
        forecast(at: place, now: now).spells
    }

    /// The hours to show at `place`, the place of the day on screen.
    func hours(at place: Place?, now: Date) -> [SkyHour] {
        forecast(at: place, now: now).hours
    }

    /// Empty for another place, since a new one's forecast can arrive before its day and mustn't
    /// mark the old one, and past `ForecastCache.retention`, since the app can stay in memory for days.
    /// `now` is the real time, never the debug drawer's, since `askedAt` is.
    private func forecast(at place: Place?, now: Date) -> Forecast {
        guard place == self.place, let shown, !ForecastCache.isExpired(shown.askedAt, at: now) else {
            return Forecast()
        }
        return shown.forecast
    }

    /// Calls `load` after each `refreshInterval` until cancelled. Tests replace `sleep` so they
    /// never wait for real.
    static func refresh(
        sleep: (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
        load: () async -> Void
    ) async {
        while (try? await sleep(refreshInterval)) != nil {
            await load()
        }
    }

    /// Loads the forecast for `Forecast.window` in `calendar`, which is the day store's, so the
    /// window follows the zone days are windowed to: the device's, or a chosen place's. A new
    /// place clears the forecast at once, its last one shows until the new one arrives, and an
    /// answer for a place that has since changed is dropped.
    func load(at place: Place?, now: Date, calendar: Calendar) async {
        if place != self.place {
            self.place = place
            shown = nil
        }
        guard let place else {
            return
        }
        guard let window = Forecast.window(at: now, calendar: calendar) else {
            return
        }
        // Another window's can be newer, and what's shown too old by now.
        if let last = await provider.lastForecast(at: place), place == self.place,
           last.askedAt > shown?.askedAt ?? .distantPast {
            shown = last
        }
        do {
            let answer = try await provider.forecast(from: window.start, to: window.end, at: place)
            if place == self.place {
                shown = answer
            }
        } catch {
            // Weather only adds to the timeline, so a failure keeps what's shown.
        }
    }
}
