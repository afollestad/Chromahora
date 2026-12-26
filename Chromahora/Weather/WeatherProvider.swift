//
//  WeatherProvider.swift
//  Chromahora
//

import Foundation

/// What one forecast request brings back: the spells the timeline marks, and the hours the
/// day's light and sky readings come from.
nonisolated struct Forecast: Codable, Equatable, Sendable {
    /// WeatherKit forecasts hourly about ten days out, so one request covers every day it can.
    static let days = 10

    var spells: [WeatherSpell] = []
    var hours: [SkyHour] = []

    /// The window to ask for at `now`: `days` days from the start of its day in `calendar`,
    /// the zone days are windowed to.
    static func window(at now: Date, calendar: Calendar) -> DateInterval? {
        let start = calendar.startOfDay(for: now)
        // A day that starts at 1 AM, as Santiago's does when its clocks skip midnight, would put
        // the end at 1 AM too, an hour into the day after.
        return calendar.date(byAdding: .day, value: days, to: start).map { DateInterval(start: start, end: calendar.startOfDay(for: $0)) }
    }
}

nonisolated extension Forecast {
    /// The forecast for `window` that `weather` and `sky`, two readings of the same hours, make.
    ///
    /// The first and last hours can run past the window. They're cut there, or a day with no other
    /// weather would show a sliver of it.
    init(weather: [WeatherHour], sky: [SkyHour], within window: DateInterval) {
        spells = WeatherSpell.spells(from: weather).compactMap { spell in
            spell.interval.overlap(with: window).map { interval in
                var spell = spell
                spell.interval = interval
                return spell
            }
        }
        hours = sky.compactMap { hour in
            hour.interval.overlap(with: window).map { interval in
                var hour = hour
                hour.interval = interval
                return hour
            }
        }
    }
}

nonisolated extension DateInterval {
    /// The time this shares with `other`, or nil where they only touch or miss.
    func overlap(with other: DateInterval) -> DateInterval? {
        intersection(with: other).flatMap { $0.duration > 0 ? $0 : nil }
    }
}

/// A source of forecasts. Weather only adds to the timeline, so callers treat a failure as
/// no new weather, never as a failed day.
protocol WeatherProvider {
    /// The forecast at `place` from `start` to `end`, its spells and hours each in time order, and
    /// when it was asked for, which can be a while ago.
    func forecast(from start: Date, to end: Date, at place: Place) async throws -> ForecastRecord.Answer

    /// The last forecast it kept for `place`, without asking for another.
    func lastForecast(at place: Place) async -> ForecastRecord.Answer?
}

extension WeatherProvider {
    /// None, for a provider that keeps nothing.
    func lastForecast(at place: Place) async -> ForecastRecord.Answer? {
        nil
    }
}

/// Serves `WeatherSpell.mock`'s and `SkyHour.mock`'s day for every day in the range, for
/// previews and the debug drawer.
struct MockWeatherProvider: WeatherProvider {
    var calendar: Calendar = .current

    func forecast(from start: Date, to end: Date, at place: Place) async throws -> ForecastRecord.Answer {
        var forecast = Forecast()
        var day = calendar.startOfDay(for: start)
        while day < end {
            forecast.spells += WeatherSpell.mock(for: day, calendar: calendar)
            forecast.hours += SkyHour.mock(for: day, calendar: calendar)
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else {
                break
            }
            day = next
        }
        return ForecastRecord.Answer(askedAt: .now, forecast: forecast)
    }
}

nonisolated extension WeatherSpell {
    /// A day that passes through most conditions: clear until 4 AM, cloudy until 9, partly
    /// cloudy until 3 PM, rain until 5, then clear, in local clock time on the day containing `date`.
    static func mock(for date: Date = .now, calendar: Calendar = .current) -> [WeatherSpell] {
        let dayStart = calendar.startOfDay(for: date)
        // Where the next day starts, which a day added to this one's start misses by an hour
        // where clocks spring forward at midnight, as Santiago's do, and the day starts at 1 AM.
        let dayEnd = calendar.dateInterval(of: .day, for: dayStart)?.end
            ?? dayStart.addingTimeInterval(24 * 60 * 60)

        func at(_ hour: Int) -> Date {
            calendar.date(bySettingHour: hour, minute: 0, second: 0, of: dayStart)
                ?? dayStart.addingTimeInterval(TimeInterval(hour * 60 * 60))
        }

        let shape: [(condition: SkyCondition, start: Date)] = [
            (.clear, dayStart), (.cloudy, at(4)), (.partlyCloudy, at(9)), (.rain, at(15)), (.clear, at(17))
        ]
        func cover(_ condition: SkyCondition) -> Double {
            switch condition {
            case .clear: 0.1
            case .partlyCloudy: 0.45
            default: 0.9
            }
        }

        let ends = shape.dropFirst().map(\.start) + [dayEnd]
        return zip(shape, ends).map { spell, end in
            WeatherSpell(
                condition: spell.condition,
                interval: DateInterval(start: spell.start, end: end),
                precipitationChance: spell.condition == .rain ? 0.8 : 0.1,
                cloudCover: cover(spell.condition)
            )
        }
    }
}
