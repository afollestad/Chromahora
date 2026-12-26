//
//  DayTitleTests.swift
//  ChromahoraTests
//

import Foundation
import Testing
@testable import Chromahora

struct DayTitleTests {
    /// Monday evening in GMT is already Tuesday in Tokyo. Read in the process's zone instead, one of
    /// the two would name the wrong day wherever the tests run.
    @Test func titlesReadInTheGivenZone() throws {
        let mondayEvening = Date(timeIntervalSince1970: 1_790_000_000 + 6 * 60 * 60)
        let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))

        #expect(mondayEvening.dayTitle(in: .gmt) == "Monday, September 21")
        #expect(mondayEvening.dayTitle(in: tokyo) == "Tuesday, September 22")
        #expect(mondayEvening.shortDayTitle(in: .gmt) == "Mon, Sep 21")
        #expect(mondayEvening.shortDayTitle(in: tokyo) == "Tue, Sep 22")
    }

    /// Clocks in Santiago go forward at midnight on September 6, 2026, so that day starts at 1 AM.
    @Test func aDayThatStartsLateIsStillADayAway() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Santiago"))
        func date(_ day: Int, _ hour: Int) throws -> Date {
            try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: day, hour: hour)))
        }
        let shortDay = calendar.startOfDay(for: try date(6, 12))
        #expect(shortDay == (try date(6, 1)))

        #expect(calendar.days(from: shortDay, to: try date(7, 0)) == 1)
        #expect(calendar.days(from: try date(7, 0), to: shortDay) == -1)
        #expect(calendar.days(from: try date(5, 23), to: shortDay) == 1)
        #expect(calendar.days(from: shortDay, to: try date(5, 23)) == -1)
        #expect(calendar.days(from: shortDay, to: try date(6, 23)) == 0)
    }
}
