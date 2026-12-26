//
//  ForecastTests.swift
//  ChromahoraTests
//

import Foundation
import Testing
@testable import Chromahora

struct ForecastTests {
    /// Santiago's clocks skip midnight on September 6, 2026, so that day starts at 1 AM.
    @Test(arguments: [5, 6, 7])
    func theWindowHoldsTenWholeDays(from day: Int) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Santiago"))
        let noon = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: day, hour: 12)))

        let window = try #require(Forecast.window(at: noon, calendar: calendar))

        #expect(window.start == calendar.startOfDay(for: noon))
        #expect(window.end == calendar.date(from: DateComponents(year: 2026, month: 9, day: day + 10)))
    }

    /// India's midnight falls half an hour into one of WeatherKit's hours. That hour is needed to
    /// rate the small hours, but mustn't show on the day before.
    @Test func theHoursAtEitherEndStayWithinTheWindow() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Kolkata"))
        let today = SolarDay.mock(for: Date(timeIntervalSince1970: 1_790_000_000), calendar: calendar)
        let dates = stride(
            from: SkyHour.start(ofHourContaining: today.dayStart), to: today.dayEnd.addingTimeInterval(3600), by: SkyHour.duration
        )

        let forecast = Forecast(
            weather: dates.map { WeatherHour(date: $0, cloudCover: 0.1, precipitation: nil, precipitationChance: 0, isFoggy: false) },
            sky: dates.map(clearHour),
            within: DateInterval(start: today.dayStart, end: today.dayEnd)
        )

        #expect(forecast.spells.map(\.interval) == [DateInterval(start: today.dayStart, end: today.dayEnd)])
        #expect(forecast.hours.count == 25)
        #expect(forecast.hours.first?.interval == DateInterval(start: today.dayStart, duration: 1800))
        #expect(forecast.hours.last?.interval == DateInterval(start: today.dayEnd.addingTimeInterval(-1800), end: today.dayEnd))
        #expect(PhotoOutlook.sessions(on: today, hours: forecast.hours).map(\.kind) == [.beforeDawn, .morning, .daylight, .evening, .night])
    }

    private func clearHour(from date: Date) -> SkyHour {
        SkyHour(
            interval: DateInterval(start: date, duration: SkyHour.duration), uvIndex: 0, lowCloud: 0, midCloud: 0, highCloud: 0,
            cloudCover: 0.1, visibility: 10_000, precipitation: nil, precipitationChance: 0, windSpeed: 0
        )
    }
}
