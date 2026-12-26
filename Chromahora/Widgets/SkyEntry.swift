//
//  SkyEntry.swift
//  Chromahora
//

import Foundation
import WidgetKit

/// What the widgets show, loaded once for a timeline and shared by its entries: the place, the
/// days around now there, and the sky over them.
nonisolated struct SkyContent: Sendable {
    let place: Place
    /// The device's town from the app's last lookup. Nil for a cell the app hasn't named yet,
    /// which the title calls "Current Location" until it does.
    let deviceName: String?
    let run: DayRun
    /// The forecast's spells over the run. Empty without weather, which the widgets then leave
    /// out, Apple Weather's mark with it.
    let spells: [WeatherSpell]
    /// The forecast's hours over the run, which the outlooks and cloud cover read. Empty without
    /// weather, like the spells.
    let hours: [SkyHour]
    /// When the forecast is too old to show. Nil without weather.
    var weatherEnd: Date?

    /// What an entry at `date` shows: all of this, less the weather from `weatherEnd` on.
    func content(at date: Date) -> SkyContent {
        guard let weatherEnd, date >= weatherEnd else {
            return self
        }
        return SkyContent(place: place, deviceName: deviceName, run: run, spells: [], hours: [])
    }

    /// The spell the sky is under at `date`.
    func spell(at date: Date) -> WeatherSpell? {
        spells.first { $0.interval.start <= date && date < $0.interval.end }
    }

    /// The morning or evening session `magicHour`, one of the run's golden or blue hours,
    /// belongs to, while the forecast covers it.
    func session(for magicHour: DaySegment) -> OutlookSession? {
        PhotoOutlook.session(for: magicHour, in: run, hours: hours)
    }

    /// `day`'s sessions the forecast covers, with the run's golden and blue hours whole across midnight.
    func sessions(on day: SolarDay) -> [OutlookSession] {
        PhotoOutlook.sessions(on: day, in: run, hours: hours)
    }

    /// The share of the sky covered over `interval`, while the forecast covers all of it.
    func cloudCover(over interval: DateInterval) -> Double? {
        PhotoOutlook.Readings(over: [interval], hours: hours)?.cloudCover
    }
}

/// A moment in a widget's timeline.
nonisolated struct SkyEntry: TimelineEntry, Sendable {
    enum State: Sendable {
        case loaded(SkyContent)
        /// Today's sun times couldn't load, from the cache or the network.
        case unavailable
    }

    let date: Date
    let state: State
}

nonisolated extension SkyContent {
    /// San Francisco on a typical day with weather, for the placeholder, the gallery and previews.
    static func preview(at date: Date, calendar: Calendar = .current) -> SkyContent {
        let today = SolarDay.mock(for: date, calendar: calendar)
        let tomorrow = SolarDay.mock(for: today.dayEnd, calendar: calendar)
        return SkyContent(
            place: MockPlaceProvider.sanFrancisco,
            deviceName: "San Francisco",
            run: DayRun(today, then: [tomorrow]),
            spells: WeatherSpell.mock(for: today.dayStart, calendar: calendar) + WeatherSpell.mock(for: tomorrow.dayStart, calendar: calendar),
            hours: SkyHour.mock(for: today.dayStart, calendar: calendar) + SkyHour.mock(for: tomorrow.dayStart, calendar: calendar)
        )
    }
}
