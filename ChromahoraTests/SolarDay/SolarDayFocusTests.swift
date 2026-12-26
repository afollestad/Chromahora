//
//  SolarDayFocusTests.swift
//  ChromahoraTests
//

import Foundation
import Testing
@testable import Chromahora

struct SolarDayFocusTests {
    private let calendar = Calendar(identifier: .gregorian)
    private let date = Date(timeIntervalSince1970: 1_790_000_000)

    @Test func focusesOnNowWithinTheDay() {
        let day = SolarDay.mock(for: date, calendar: calendar)

        #expect(day.focusDate(now: date) == date)
    }

    @Test func focusesOnDaylightOnAnotherDay() throws {
        let day = SolarDay.mock(for: date, calendar: calendar)
        let daylight = try #require(day.segments.first { $0.phase == .daylight })

        #expect(day.focusDate(now: day.dayEnd.addingTimeInterval(3600)) == daylight.midpoint)
    }

    /// Longyearbyen's early August has a few minutes of daylight left just after midnight.
    @Test func focusesOnTheLongestDaylight() throws {
        let mock = SolarDay.mock(for: date, calendar: calendar)
        func at(_ hours: Double) -> Date {
            mock.dayStart.addingTimeInterval(hours * 60 * 60)
        }
        let day = SolarDay(
            calendar: calendar,
            dayStart: mock.dayStart,
            dayEnd: mock.dayEnd,
            initialPhase: .daylight,
            transitions: [
                PhaseTransition(date: at(0.25), from: .daylight, into: .goldenHour),
                PhaseTransition(date: at(2), from: .goldenHour, into: .daylight)
            ],
            sunrises: [],
            sunsets: []
        )

        let longest = try #require(day.segments.last)

        #expect(day.focusDate(now: day.dayEnd.addingTimeInterval(3600)) == longest.midpoint)
    }

    /// A winter day that never reaches daylight centers on its golden hour instead.
    @Test func focusesOnGoldenHourWithoutDaylight() throws {
        let day = SolarDay.mock(.allDayGolden, for: date, calendar: calendar)
        let golden = try #require(day.segments.first { $0.phase == .goldenHour })

        #expect(day.focusDate(now: day.dayEnd.addingTimeInterval(3600)) == golden.midpoint)
    }

    @Test func focusesOnTheMiddleOfAPolarNight() {
        let day = SolarDay.mock(.polarNight, for: date, calendar: calendar)

        #expect(day.focusDate(now: day.dayEnd.addingTimeInterval(3600)) == day.dayStart.addingTimeInterval(day.duration / 2))
    }
}
