//
//  DayRunTests.swift
//  ChromahoraTests
//

import Foundation
import Testing
@testable import Chromahora

struct DayRunTests {
    /// GMT, so the mock days' clock times read the same wherever the tests run.
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    /// A time in September 2026, on the 16th unless given another day.
    private func time(day: Int = 16, _ hour: Int, _ minute: Int = 0) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: day, hour: hour, minute: minute)))
    }

    /// `days` days of `scenario` from September 16.
    private func run(_ scenario: MockScenario, days: Int = 2) throws -> DayRun {
        let first = SolarDay.mock(scenario, for: try time(12), calendar: calendar)
        let later = try (1..<days).map { SolarDay.mock(scenario, for: try time(day: 16 + $0, 12), calendar: calendar) }
        return DayRun(first, then: later)
    }

    /// The days of `fixture`, which holds three in a row.
    private func run(_ fixture: SunriseSunsetFixtures.Fixture) throws -> DayRun {
        let days = try fixture.days()
        return DayRun(days[0], then: Array(days.dropFirst()))
    }

    private func starts(_ segments: [DaySegment]) -> [Date] {
        segments.map(\.interval.start)
    }

    @Test(arguments: MockScenario.allCases)
    func segmentsTileTheRunWithoutRepeatingAPhase(scenario: MockScenario) throws {
        let run = try run(scenario)

        #expect(run.segments.first?.interval.start == run.start)
        #expect(run.segments.last?.interval.end == run.end)
        for (earlier, later) in zip(run.segments, run.segments.dropFirst()) {
            #expect(earlier.interval.end == later.interval.start)
            #expect(earlier.phase != later.phase)
        }
        #expect(run.segments.map(\.id) == Array(run.segments.indices))
    }

    @Test func mergesAPhaseAcrossMidnight() throws {
        let run = try run(.typical)
        let lateNight = try time(23)
        let night = try #require(run.segments.first { $0.interval.contains(lateNight) })

        #expect(night.interval == DateInterval(start: try time(19, 36), end: try time(day: 17, 6, 12)))
        #expect(night.span == .range)
        // Seven phases a day, with the night between them counted once.
        #expect(run.segments.count == 13)
        #expect(run.segments.first?.span == .until)
        #expect(run.segments.last?.span == .from)
    }

    @Test func midnightSunIsOneSegmentAllRun() throws {
        let run = try run(.midnightSun)

        #expect(run.segments.count == 1)
        #expect(run.segments.first?.span == .allDay)
    }

    /// Santiago's clocks spring forward at midnight on September 6, so that day starts at 1 AM,
    /// and the next still follows it at midnight.
    @Test func aDayStartingAtOneStillLeadsIntoTheNext() throws {
        var santiago = Calendar(identifier: .gregorian)
        santiago.timeZone = try #require(TimeZone(identifier: "America/Santiago"))
        let noon = try #require(santiago.date(from: DateComponents(year: 2026, month: 9, day: 6, hour: 12)))
        let today = SolarDay.mock(for: noon, calendar: santiago)
        let tomorrow = SolarDay.mock(for: today.dayEnd, calendar: santiago)

        #expect(today.duration == 23 * 60 * 60)
        #expect(DayRun(today, then: [tomorrow]).days.count == 2)
    }

    @Test func dropsADayThatDoesNotFollow() throws {
        let first = SolarDay.mock(for: try time(12), calendar: calendar)
        let skipped = SolarDay.mock(for: try time(day: 18, 12), calendar: calendar)

        #expect(DayRun(first, then: [skipped]).days == [first])
    }

    @Test func magicHourIsTheNextToStart() throws {
        let magicHour = try #require(try run(.typical).magicHour(at: try time(16, 30)))

        #expect(magicHour.phase == .goldenHour)
        #expect(magicHour.interval == DateInterval(start: try time(18, 5), end: try time(19, 10)))
    }

    @Test func magicHourUnderWayHoldsUntilItEnds() throws {
        let run = try run(.typical)

        #expect(run.magicHour(at: try time(18, 30))?.phase == .goldenHour)
        // At a change of phase, the one starting is under way.
        #expect(run.magicHour(at: try time(19, 10))?.phase == .blueHour)
    }

    @Test func magicHourAfterDarkIsTomorrowMorning() throws {
        let magicHour = try #require(try run(.typical).magicHour(at: try time(22)))

        #expect(magicHour.phase == .blueHour)
        #expect(magicHour.interval.start == (try time(day: 17, 6, 12)))
    }

    @Test func blueHourPastMidnightReadsAsOne() throws {
        let magicHour = try #require(try run(.blueHourPastMidnight).magicHour(at: try time(23, 30)))

        #expect(magicHour.interval == DateInterval(start: try time(23, 17), end: try time(day: 17, 0, 10)))
        #expect(magicHour.span == .range)
    }

    @Test func magicHourCutOffByTheRunKeepsItsSpan() throws {
        let run = try run(.blueHourPastMidnight, days: 1)

        #expect(run.magicHour(at: try time(0, 5))?.span == .until)
        #expect(run.magicHour(at: try time(23, 30))?.span == .from)
    }

    @Test(arguments: [MockScenario.midnightSun, .polarNight])
    func noMagicHourComesInAPolarRun(scenario: MockScenario) throws {
        #expect(try run(scenario).magicHour(at: try time(12)) == nil)
    }

    @Test func segmentsFromStartWithTheOneUnderWay() throws {
        let segments = try run(.typical).segments(from: try time(18, 30))

        #expect(segments.prefix(3).map(\.phase) == [.goldenHour, .blueHour, .night])
    }

    @Test func nextSunEventCrossesMidnight() throws {
        let run = try run(.typical)

        #expect(run.nextSunEvent(after: try time(12))?.kind == .sunset)
        #expect(run.nextSunEvent(after: try time(20))?.date == (try time(day: 17, 6, 58)))
        #expect(try self.run(.polarNight).nextSunEvent(after: try time(12)) == nil)
    }

    @Test func darkSkyJoinsAcrossMidnight() throws {
        let run = try run(.typical)
        // The moon sets at 10:07 PM, and astronomical night lasts until 5:23 AM.
        let tonight = DayRun.DarkSky.stretch(DateInterval(start: try time(22, 7), end: try time(day: 17, 5, 23)), span: .range)

        #expect(run.darkSky(at: try time(12)) == tonight)
        #expect(run.darkSky(at: try time(23)) == tonight)
    }

    @Test(arguments: [MockScenario.midnightSun, .goldenNight])
    func darkSkyNeverComesWhenNightDoesNot(scenario: MockScenario) throws {
        #expect(try run(scenario).darkSky(at: try time(12)) == .neverDark)
    }

    /// Reykjavík's December moon is up through both of its nights.
    @Test func darkSkyNeverComesWithTheMoonUpAllNight() throws {
        #expect(try run(.allDayGolden).darkSky(at: try time(12)) == .moonUp)
    }

    /// The moon rises at 9:30 PM, so the sky is dark only until then, and after midnight the run
    /// starts too late to know that it ever was.
    @Test func theMoonUpAfterADarkSkyIsUpUntilDawn() throws {
        var today = SolarDay.mock(for: try time(12), calendar: calendar)
        today.moon = SolarDay.Moon(phase: .waningGibbous, illumination: 0.8, rise: try time(21, 30), set: try time(8))
        var tomorrow = SolarDay.mock(for: try time(day: 17, 12), calendar: calendar)
        tomorrow.moon = SolarDay.Moon(phase: .waningGibbous, illumination: 0.7, rise: try time(day: 17, 22, 10), set: try time(day: 17, 9))
        let run = DayRun(today, then: [tomorrow])
        let tonight = DateInterval(start: try #require(today.astronomicalNight.last).start, end: try time(21, 30))

        #expect(run.darkSky(at: try time(12)) == .stretch(tonight, span: .range))
        #expect(run.darkSky(at: try time(21)) == .stretch(tonight, span: .range))
        #expect(run.darkSky(at: try time(21, 30)) == .moonUpUntilDawn)
        #expect(run.darkSky(at: try time(day: 17, 1)) == .moonUpUntilDawn)
        #expect(DayRun(tomorrow).darkSky(at: try time(day: 17, 1)) == .moonUpUntilDawn)
    }

    /// Without tomorrow there's no telling whether the next night gets dark, or whether the moon
    /// sets before tonight's dawn.
    @Test func aRunThatEndsTooSoonCantRuleOutADarkSky() throws {
        var today = SolarDay.mock(for: try time(12), calendar: calendar)
        today.moon = SolarDay.Moon(phase: .waxingGibbous, illumination: 0.8, rise: try time(17), set: nil)

        #expect(DayRun(today).darkSky(at: try time(20)) == nil)
        #expect(try run(.goldenNight, days: 1).darkSky(at: try time(15)) == nil)
        #expect(try run(.goldenNight).darkSky(at: try time(day: 17, 15)) == nil)
    }

    /// This morning's night came after midnight and is over, and the next is past the run.
    @Test func aNightAlreadyOverLeavesTheNextUntold() throws {
        var today = SolarDay.mock(.blueHourPastMidnight, for: try time(12), calendar: calendar)
        today.astronomicalNight = [DateInterval(start: try time(0, 30), end: try time(1, 30))]

        #expect(DayRun(today).darkSky(at: try time(4)) == nil)
    }

    /// The night under way after the run's last midnight is all in the run, whatever comes after.
    @Test func aNightUnderWayThatStaysLightIsNeverDark() throws {
        #expect(try run(.goldenNight).darkSky(at: try time(day: 17, 0, 30)) == .neverDark)
        #expect(try run(.goldenNight, days: 1).darkSky(at: try time(0, 30)) == .neverDark)
    }

    /// Longyearbyen's December moon neither rises nor sets, so there's no telling.
    @Test func darkSkyIsUnknownWithoutMoonTimes() throws {
        #expect(try run(.polarNight).darkSky(at: try time(12)) == nil)
    }

    /// The evening can't place its moon, but after midnight it's down, so tonight is dark until
    /// dawn from whenever it set.
    @Test func darkSkyAfterAnUnknownEveningReadsUntil() throws {
        let unknown = SolarDay.mock(.polarNight, for: try time(12), calendar: calendar)
        let known = SolarDay.mock(.typical, for: try time(day: 17, 12), calendar: calendar)
        let tonight = DayRun.DarkSky.stretch(DateInterval(start: try time(day: 17, 0), end: try time(day: 17, 5, 23)), span: .until)

        #expect(DayRun(unknown, then: [known]).darkSky(at: try time(12)) == tonight)
    }

    /// After midnight, tonight's dark sky still began the evening before.
    @Test func darkSkyAfterMidnightKeepsItsEveningStart() throws {
        let tonight = DayRun.DarkSky.stretch(DateInterval(start: try time(22, 7), end: try time(day: 17, 5, 23)), span: .range)

        #expect(try run(.typical).darkSky(at: try time(day: 17, 0, 30)) == tonight)
    }

    /// Tonight the moon rises before the sky is fully dark, so tomorrow night's short dark sky,
    /// before its later moonrise, mustn't stand in for tonight's.
    @Test func tomorrowNightsDarkSkyIsNotTonights() throws {
        var today = SolarDay.mock(for: try time(12), calendar: calendar)
        today.moon = SolarDay.Moon(phase: .waningGibbous, illumination: 0.9, rise: try time(20, 30), set: try time(6))
        var tomorrow = SolarDay.mock(for: try time(day: 17, 12), calendar: calendar)
        tomorrow.moon = SolarDay.Moon(phase: .waningGibbous, illumination: 0.85, rise: try time(day: 17, 21, 20), set: try time(day: 17, 7))
        let run = DayRun(today, then: [tomorrow])

        #expect(run.darkSky(at: try time(20)) == .moonUp)
        #expect(run.darkSky(at: try #require(today.astronomicalNight.last).start) == .moonUpUntilDawn)
        let tomorrowNight = DateInterval(start: try time(day: 17, 20, 44), end: try time(day: 17, 21, 20))
        #expect(run.darkSky(at: try time(day: 17, 12)) == .stretch(tomorrowNight, span: .range))
    }

    /// Tomorrow can't place its moon, so tonight's dark sky may run on past midnight.
    @Test func darkSkyRunningIntoAnUnknownDayReadsFrom() throws {
        let known = SolarDay.mock(.typical, for: try time(12), calendar: calendar)
        let unknown = SolarDay.mock(.polarNight, for: try time(day: 17, 12), calendar: calendar)
        let tonight = DayRun.DarkSky.stretch(DateInterval(start: try time(22, 7), end: try time(day: 17, 0)), span: .from)

        #expect(DayRun(known, then: [unknown]).darkSky(at: try time(12)) == tonight)
    }

    /// The interval style would name both dates for a range that crosses midnight.
    @Test func aRangeAcrossMidnightGivesOnlyItsTimes() throws {
        let run = try run(.typical)
        let tonight = DateInterval(start: try time(22, 7), end: try time(day: 17, 5, 23))
        let evening = DateInterval(start: try time(18, 5), end: try time(19, 10))

        #expect(run.rangeText(tonight, span: .range) == "\(run.timeText(tonight.start))\u{2009}–\u{2009}\(run.timeText(tonight.end))")
        #expect(run.rangeText(evening, span: .range) == run.days[0].rangeText(evening, span: .range))
        #expect(!run.rangeText(tonight, span: .range).contains("2026"))
    }

    @Test func featuredDayTurnsOverOnceItsLastMagicHourEnds() throws {
        let run = try run(.typical)

        #expect(run.featuredDay(at: try time(19, 35)) == run.days[0])
        #expect(run.featuredDay(at: try time(19, 36)) == run.days[1])
        #expect(try self.run(.typical, days: 1).featuredDay(at: try time(20)) == run.days[0])
    }

    /// By morning the day's only golden hour so far is over, but it was the evening before's, and
    /// this evening's starts just after midnight.
    @Test func featuredDayWaitsForAnEveningAfterMidnight() throws {
        let today = try dayWithADip(on: 16)
        let run = DayRun(today, then: [try dayWithADip(on: 17)])

        #expect(run.featuredDay(at: try time(9)) == today)
        #expect(starts(run.ends(of: today).evening.magicHours) == [try time(day: 17, 0, 4)])
    }

    @Test func featuredDayStaysWithoutAMagicHour() throws {
        let run = try run(.midnightSun)

        #expect(run.featuredDay(at: try time(20)) == run.days[0])
    }

    @Test func aTypicalDayPartsAtNoon() throws {
        let run = try run(.typical)

        let ends = run.ends(of: run.days[0])

        #expect(starts(ends.morning.magicHours) == [try time(6, 12), try time(6, 38)])
        #expect(starts(ends.evening.magicHours) == [try time(18, 5), try time(19, 10)])
        #expect(ends.morning.event?.kind == .sunrise)
        #expect(ends.evening.event?.kind == .sunset)
    }

    /// The blue hour that ends at 12:10 AM began the evening before, and the evening's own runs
    /// on into the next day whole.
    @Test func aBlueHourAcrossMidnightBelongsToTheEveningItStarts() throws {
        let run = try run(.blueHourPastMidnight)

        let ends = run.ends(of: run.days[0])

        #expect(starts(ends.morning.magicHours) == [try time(1, 50), try time(2, 43)])
        #expect(starts(ends.evening.magicHours) == [try time(21, 6), try time(23, 17)])
        #expect(ends.evening.magicHours.last?.interval.end == (try time(day: 17, 0, 10)))
    }

    /// Reykjavík's December has no daylight, so its day parts in the middle of its golden hour.
    @Test func aDayWithoutDaylightPartsInItsBrightestPhase() throws {
        let run = try run(.allDayGolden)

        let ends = run.ends(of: run.days[0])

        #expect(starts(ends.morning.magicHours) == [try time(10, 3), try time(10, 30)])
        #expect(starts(ends.evening.magicHours) == [try time(16, 21)])
    }

    /// Near the poles in early May, the sun dips into golden hour just after midnight, parting
    /// daylight in two.
    private func dayWithADip(on day: Int) throws -> SolarDay {
        SolarDay(
            calendar: calendar,
            dayStart: try time(day: day, 0),
            dayEnd: try time(day: day + 1, 0),
            initialPhase: .daylight,
            transitions: [
                PhaseTransition(date: try time(day: day, 0, 4), from: .daylight, into: .goldenHour),
                PhaseTransition(date: try time(day: day, 1, 24), from: .goldenHour, into: .daylight)
            ],
            sunrises: [],
            sunsets: []
        )
    }

    /// Noon is the middle of the longer part of the daylight.
    @Test func aDipAroundMidnightDoesNotMoveNoon() throws {
        let day = try dayWithADip(on: 16)

        let ends = DayRun(day).ends(of: day)

        #expect(ends.morning.magicHours.isEmpty)
        #expect(ends.evening.magicHours.isEmpty)
    }

    /// Fairbanks on July 14, whose sunset comes seconds after midnight, and on the 15th, which has
    /// another before the next.
    @Test func anEveningsSunsetCanComeAfterMidnight() throws {
        let run = try run(SunriseSunsetFixtures.fairbanksJuly)

        #expect(run.ends(of: run.days[0]).evening.event?.date == run.days[1].sunsets.first)
        #expect(run.ends(of: run.days[1]).evening.event?.date == run.days[1].sunsets.last)
        #expect(DayRun(run.days[0]).ends(of: run.days[0]).evening.event == nil)
    }

    /// Anchorage on July 8: the 7th's blue hour runs from 12:25 to 1:26 AM, before an hour of night,
    /// and the 8th's own starts at 12:23 AM on the 9th.
    @Test func aBlueHourAfterMidnightIsTheEveningBefores() throws {
        let run = try run(SunriseSunsetFixtures.anchorageJuly)
        let ends = run.ends(of: run.days[1])

        // The 8th opens in the 7th's golden hour, then passes through its blue hour and the night.
        #expect(ends.morning.magicHours.map(\.interval) == run.days[1].segments[3...4].map(\.interval))
        #expect(ends.evening.magicHours.map(\.phase) == [.goldenHour, .blueHour])
        #expect(ends.evening.magicHours.last?.interval == run.days[2].segments[1].interval)
        #expect(run.ends(of: run.days[0]).evening.magicHours.last?.interval == run.days[1].segments[1].interval)
    }

    /// Vorkuta in May, where Moscow time puts the middle of the night near 10:45 PM, so the golden
    /// hour before a sunrise after midnight starts the evening before.
    @Test func aGoldenHourLateInTheEveningIsTheNextMornings() throws {
        func day(_ day: Int) throws -> SolarDay {
            SolarDay(
                calendar: calendar,
                dayStart: try time(day: day, 0),
                dayEnd: try time(day: day + 1, 0),
                initialPhase: .goldenHour,
                transitions: [
                    PhaseTransition(date: try time(day: day, 2, 47), from: .goldenHour, into: .daylight),
                    PhaseTransition(date: try time(day: day, 18, 37), from: .daylight, into: .goldenHour),
                    PhaseTransition(date: try time(day: day, 21, 40), from: .goldenHour, into: .blueHour),
                    PhaseTransition(date: try time(day: day, 23, 40), from: .blueHour, into: .goldenHour)
                ],
                sunrises: [try time(day: day, 1, 7)],
                sunsets: [try time(day: day, 20, 10)]
            )
        }
        let today = try day(16)
        let tomorrow = try day(17)
        let run = DayRun(today, then: [tomorrow])

        #expect(run.ends(of: today).morning.magicHours.isEmpty)
        #expect(starts(run.ends(of: today).evening.magicHours) == [try time(18, 37), try time(21, 40)])
        #expect(starts(run.ends(of: tomorrow).morning.magicHours) == [try time(23, 40)])
        #expect(run.ends(of: tomorrow).morning.event?.date == (try time(day: 17, 1, 7)))
        #expect(run.featuredDay(at: try time(23, 45)) == tomorrow)
    }

    /// Windowed to Tokyo, San Francisco's evening comes before its morning.
    @Test func aFarTimeZonesEveningComesFirst() throws {
        let day = try SunriseSunsetFixtures.sanFranciscoInTokyo.days()[0]

        let ends = DayRun(day).ends(of: day)

        #expect(ends.evening.magicHours.map(\.interval) == day.segments[1...2].map(\.interval))
        #expect(ends.morning.magicHours.map(\.interval) == day.segments[4...5].map(\.interval))
        #expect(ends.evening.event?.date == day.sunsets.first)
        #expect(ends.morning.event?.date == day.sunrises.first)
    }

    /// Anchorage on June 21, when the sky never gets darker than one blue hour, which starts after
    /// midnight. It darkens into it, so it's the evening's, as one that starts before midnight is.
    @Test func aBlueHourThroughTheNightIsTheEvenings() throws {
        let run = try run(SunriseSunsetFixtures.anchorageJune)

        #expect(run.ends(of: run.days[0]).evening.magicHours.map(\.phase) == [.goldenHour, .blueHour])
        #expect(run.ends(of: run.days[1]).morning.magicHours.map(\.phase) == [.goldenHour])
    }

    @Test func aMidnightSunHasNeitherEnd() throws {
        let run = try run(.midnightSun)

        let ends = run.ends(of: run.days[0])

        #expect(ends.morning.magicHours.isEmpty && ends.morning.event == nil)
        #expect(ends.evening.magicHours.isEmpty && ends.evening.event == nil)
    }
}
