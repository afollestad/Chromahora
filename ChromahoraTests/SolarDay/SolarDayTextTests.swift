//
//  SolarDayTextTests.swift
//  ChromahoraTests
//

import Foundation
import Testing
@testable import Chromahora

struct SolarDayTextTests {
    private let date = Date(timeIntervalSince1970: 1_790_000_000)

    /// The typical mock in GMT: night until 6:12 AM, blue hour to 6:38, golden hour to 7:42,
    /// and night again from 7:36 PM.
    private var day: SolarDay { .mock(for: date, calendar: calendar(.gmt)) }

    @Test func rangesGiveBothEndsOrOnlyTheSideOnThisDay() {
        let segments = day.segments

        #expect(plain(day.rangeText(of: segments[0])) == "until 6:12 AM")
        #expect(plain(day.rangeText(of: segments[1])) == "6:12 – 6:38 AM")
        #expect(plain(day.rangeText(of: segments[6])) == "from 7:36 PM")
        #expect(plain(allDay.rangeText(of: allDay.segments[0])) == "all day")
    }

    /// Dark sky windows are cut off by midnight like phases, so they read the same way.
    @Test func anIntervalSitsInTheDayAsAPhaseWould() {
        let hour: TimeInterval = 60 * 60

        #expect(day.span(of: DateInterval(start: day.dayStart, duration: 5 * hour)) == .until)
        #expect(day.span(of: DateInterval(start: day.dayStart.addingTimeInterval(22 * hour), end: day.dayEnd)) == .from)
        #expect(day.span(of: DateInterval(start: day.dayStart.addingTimeInterval(hour), duration: hour)) == .range)
        #expect(day.span(of: DateInterval(start: day.dayStart, end: day.dayEnd)) == .allDay)
    }

    @Test func startingALineCapitalizesTheWordsOnly() {
        let segments = day.segments

        #expect(plain(day.rangeText(of: segments[0], startsLine: true)) == "Until 6:12 AM")
        #expect(plain(day.rangeText(of: segments[1], startsLine: true)) == "6:12 – 6:38 AM")
        #expect(plain(day.rangeText(of: segments[6], startsLine: true)) == "From 7:36 PM")
        #expect(plain(allDay.rangeText(of: allDay.segments[0], startsLine: true)) == "All day")
    }

    /// iOS 26 pads the hour to "07:36" when asked for one without its AM or PM.
    @Test func clockTextLeavesOutTheHalfOfTheDay() {
        #expect(day.clockText(day.segments[6].interval.start) == "7:36")
        #expect(day.dayHalfText(day.segments[6].interval.start) == "PM")
    }

    /// Two zones 14 hours apart can't both match the process's, so a time read in the
    /// process's zone fails one of them.
    @Test func timesReadInTheDaysOwnZone() throws {
        for zone in [TimeZone.gmt, try #require(TimeZone(identifier: "Pacific/Kiritimati"))] {
            let day = SolarDay.mock(for: date, calendar: calendar(zone))

            #expect(plain(day.timeText(try #require(day.sunrises.first))) == "6:58 AM")
            #expect(day.clockText(try #require(day.sunrises.first)) == "6:58")
            #expect(day.dayHalfText(try #require(day.sunrises.first)) == "AM")
            #expect(plain(day.rangeText(of: day.segments[1])) == "6:12 – 6:38 AM")
            #expect(plain(day.hourText(try #require(day.sunrises.first))) == "6 AM")
        }
    }

    /// Kiritimati is already on Tuesday. Read in the process's zone instead, both dates come out
    /// right only in Kiritimati's own.
    @Test func datesReadInTheDaysOwnZone() throws {
        let kiritimati = try #require(TimeZone(identifier: "Pacific/Kiritimati"))
        for (zone, text) in [(TimeZone.gmt, "Mon, Sep 21"), (kiritimati, "Tue, Sep 22")] {
            let day = SolarDay.mock(for: date, calendar: calendar(zone))

            #expect(day.dayText(day.dayStart) == text)
        }
    }

    /// Times drop their seconds, so 4:21:50 to 4:49:10 reads "4:21 – 4:49" though it lasts 27 minutes.
    @Test func aDurationMatchesTheTimesBesideIt() {
        let start = day.dayStart.addingTimeInterval((16 * 60 + 21) * 60 + 50)
        let interval = DateInterval(start: start, duration: 27 * 60 + 20)
        let phase = DaySegment(id: 0, phase: .goldenHour, interval: interval, span: .range)

        #expect(plain(day.rangeText(interval, span: .range)) == "4:21 – 4:49 PM")
        #expect(phase.durationText() == "28 min")
        #expect(DaySegment.durationText(of: interval) == "28 min")
    }

    /// At 6:47, an hour that reads "until 7:10 PM" has 23 minutes left, though its end is at 7:10:40.
    @Test func aCountdownMatchesTheTimesBesideIt() {
        let now = day.dayStart.addingTimeInterval((18 * 60 + 47) * 60)
        let end = now.addingTimeInterval(23 * 60 + 40)
        let interval = DateInterval(start: now.addingTimeInterval(-60 * 60), end: end)
        let phase = DaySegment(id: 0, phase: .goldenHour, interval: interval, span: .range)

        #expect(phase.countdownText(at: now) == "23 min left")
        #expect(phase.countdownText(at: end.addingTimeInterval(-20)) == "1 min left")
        #expect(phase.countdownText(at: interval.start.addingTimeInterval(-20)) == "in 1 min")
        #expect(phase.countdownText(at: now.addingTimeInterval(-3 * 60 * 60), width: .wide) == "in 2 hours")
    }

    /// A phase that runs past the loaded days has their last midnight for an end, not its own.
    @Test(arguments: [(DaySegment.Span.from, "Now"), (.allDay, "Now"), (.until, "43 min left")])
    func aCountdownNeedsThePhasesOwnEnd(span: DaySegment.Span, text: String) {
        let interval = DateInterval(start: day.dayEnd.addingTimeInterval(-60 * 60), end: day.dayEnd)
        let phase = DaySegment(id: 0, phase: .goldenHour, interval: interval, span: span)

        #expect(phase.countdownText(at: interval.start.addingTimeInterval(-2 * 60 * 60)) == "in 2 hr")
        #expect(phase.countdownText(at: day.dayEnd.addingTimeInterval(-43 * 60)) == text)
    }

    @Test func durationsReadInHoursAndMinutes() {
        let segments = day.segments

        #expect(segments[1].durationText() == "26 min")
        #expect(segments[2].durationText() == "1 hr, 4 min")
        #expect(segments[2].durationText(width: .wide) == "1 hour, 4 minutes")
    }

    /// The part of a phase on this day isn't its length.
    @Test func phasesMidnightCutsOffHaveNoDuration() {
        let segments = day.segments

        #expect(segments[0].durationText() == nil)
        #expect(segments[6].durationText() == nil)
        #expect(allDay.segments[0].durationText() == nil)
    }

    // MARK: Helpers

    private var allDay: SolarDay { .mock(.midnightSun, for: date, calendar: calendar(.gmt)) }

    private func calendar(_ zone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }

    /// Time formats put a narrow no-break space before AM and PM, and thin spaces around a
    /// range's dash.
    private func plain(_ text: String) -> String {
        text.replacing("\u{202F}", with: " ").replacing("\u{2009}", with: " ")
    }
}
