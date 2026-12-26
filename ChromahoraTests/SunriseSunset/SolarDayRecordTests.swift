//
//  SolarDayRecordTests.swift
//  ChromahoraTests
//

import Foundation
import Testing
@testable import Chromahora

/// Real responses, decoded the way the client does, drawn as the day each came from.
struct SolarDayRecordTests {
    @Test func aTypicalDayPassesThroughEveryPhase() throws {
        let day = try solarDay(from: SunriseSunsetFixtures.sanFrancisco)

        #expect(day.phaseSequence == SolarDay.mock().phaseSequence)
        #expect(day.events.map(\.title) == ["Sunrise", "Sunset"])
    }

    /// Windowed to Tokyo, San Francisco's day opens in the previous afternoon's daylight
    /// and its evening crossings come first.
    @Test func aFarTimeZoneStillChains() throws {
        let day = try solarDay(from: SunriseSunsetFixtures.sanFranciscoInTokyo)

        #expect(day.phaseSequence == [.daylight, .goldenHour, .blueHour, .night, .blueHour, .goldenHour, .daylight])
    }

    @Test(arguments: [
        (SunriseSunsetFixtures.reykjavik, MockScenario.allDayGolden),
        (SunriseSunsetFixtures.trondheim, .goldenNight),
        (SunriseSunsetFixtures.stPetersburg, .blueHourPastMidnight),
        (SunriseSunsetFixtures.tromso, .polarTwilight),
        (SunriseSunsetFixtures.longyearbyenJune, .midnightSun),
        (SunriseSunsetFixtures.longyearbyenDecember, .polarNight)
    ])
    func highLatitudeDaysMatchTheirScenarios(fixture: SunriseSunsetFixtures.Fixture, scenario: MockScenario) throws {
        let day = try solarDay(from: fixture)

        #expect(day.phaseSequence == SolarDay.mock(scenario).phaseSequence)
    }

    // MARK: Crossings after midnight

    /// Dusk on the night of July 10 is at 1:03 AM on the 11th, so the 11th's dark starts there, and its own
    /// dusk is on the 12th.
    @Test func astronomicalNightStartsAtADuskAfterMidnight() throws {
        let day = try solarDay(from: SunriseSunsetFixtures.paris)

        #expect(day.astronomicalNight == [
            DateInterval(start: Date(timeIntervalSince1970: 1_783_724_592), end: Date(timeIntervalSince1970: 1_783_730_929))
        ])
    }

    @Test func aBlueHourPastMidnightEndsInTheNextDay() throws {
        let day = try solarDay(from: SunriseSunsetFixtures.stPetersburg)

        #expect(day.segments.first?.interval == DateInterval(start: day.dayStart, end: Date(timeIntervalSince1970: 1_781_989_749)))
        #expect(day.segments.last?.span == .from)
    }

    /// The 21st's sunset at 12:46 AM is the evening of the 20th's, and its own evening's is on the 22nd.
    @Test func aSunsetAfterMidnightIsTheNextDays() throws {
        let day = try solarDay(from: SunriseSunsetFixtures.fairbanksJune)

        #expect(day.events.map(\.title) == ["Sunset", "Sunrise"])
        #expect(day.sunsets == [Date(timeIntervalSince1970: 1_782_031_581)])
    }

    @Test func aDayCanHaveTwoSunsets() throws {
        let day = try solarDay(from: SunriseSunsetFixtures.fairbanksJuly)

        #expect(day.events.map(\.title) == ["Sunset", "Sunrise", "Sunset"])
        #expect(Set(day.events.map(\.id)).count == 3)
    }

    /// The API can leave a day out of a range.
    @Test func aDayWithoutTheOneBeforeItStillDraws() throws {
        let fixture = SunriseSunsetFixtures.stPetersburg
        let record = try fixture.records()[1]

        let day = try fixture.day(on: record.date, from: [record])

        #expect(day.phaseSequence.last == .blueHour)
    }

    @Test(arguments: [(SunriseSunsetFixtures.chicagoSpringForward, 23.0), (SunriseSunsetFixtures.chicagoFallBack, 25.0)])
    func daylightSavingDaysTile(fixture: SunriseSunsetFixtures.Fixture, hours: Double) throws {
        let day = try solarDay(from: fixture)

        #expect(day.duration == hours * 60 * 60)
        #expect(day.phaseSequence == SolarDay.mock().phaseSequence)
        #expect(day.segments.allSatisfy { $0.interval.duration > 0 })
    }

    /// The full moon sets at 7 AM, just before sunrise, and rises at 6:53 PM, just before sunset.
    @Test func theMoonAndAstronomicalNightComeThrough() throws {
        let day = try solarDay(from: SunriseSunsetFixtures.sanFrancisco)
        let moon = try #require(day.moon)

        #expect(moon.phase == .full)
        #expect(moon.illumination == 0.9992)
        #expect(moon.rise == Date(timeIntervalSince1970: 1_790_474_010))
        #expect(moon.set == Date(timeIntervalSince1970: 1_790_431_250))
        #expect(day.astronomicalNight == [
            DateInterval(start: day.dayStart, end: Date(timeIntervalSince1970: 1_790_426_005)),
            DateInterval(start: Date(timeIntervalSince1970: 1_790_479_647), end: day.dayEnd)
        ])
    }

    /// Windowed to Tokyo, astronomical dusk comes before dawn, so the night falls mid-day.
    @Test func aFarTimeZonesAstronomicalNightFallsBetweenItsCrossings() throws {
        let day = try solarDay(from: SunriseSunsetFixtures.sanFranciscoInTokyo)

        #expect(day.astronomicalNight == [
            DateInterval(start: Date(timeIntervalSince1970: 1_790_393_344), end: Date(timeIntervalSince1970: 1_790_426_005))
        ])
    }

    /// Longyearbyen's December has astronomical twilight around noon but no moonrise or moonset,
    /// and Trondheim's June never reaches astronomical night.
    @Test func highLatitudesLeaveTheNightSkyPartlyUnknown() throws {
        let december = try solarDay(from: SunriseSunsetFixtures.longyearbyenDecember)
        #expect(december.astronomicalNight.count == 2)
        #expect(december.moon?.phase == .waxingGibbous)
        #expect(december.moonUp == nil)
        #expect(december.darkSky == nil)

        let june = try solarDay(from: SunriseSunsetFixtures.trondheim)
        #expect(june.astronomicalNight.isEmpty)
        #expect(june.darkSky?.isEmpty == true)
    }

    /// A name the app doesn't know only hides the moon's phase, and a response without any
    /// of the night sky still draws the day.
    @Test func anUnknownOrMissingNightSkyStillDrawsTheDay() throws {
        let json = """
            {"days": [{
                "date": "2026-09-26", "sunrise": null, "sunset": null,
                "golden_hour": {"morning": {"begin": null, "end": null}, "evening": {"begin": null, "end": null}},
                "blue_hour": {"morning": {"begin": null, "end": null}, "evening": {"begin": null, "end": null}},
                "solar_position": {"solar_noon_altitude": 50},
                "moon_phase": "Blue Moon", "moon_illumination": 100
            }]}
            """
        let day = try solarDay(from: SunriseSunsetFixtures.Fixture(timeZone: "America/Los_Angeles", json: json))

        #expect(day.phaseSequence == [.daylight])
        #expect(day.moon == SolarDay.Moon(phase: nil, illumination: 1))
        #expect(day.astronomicalNight.isEmpty)
    }

    @Test func crossingsThatDontChainAreRejected() throws {
        // Golden hour ends into daylight, then blue hour ends into night, with nothing between.
        let json = """
            {"days": [{
                "date": "2026-09-26", "sunrise": null, "sunset": null,
                "golden_hour": {"morning": {"begin": null, "end": 1790433343}, "evening": {"begin": null, "end": null}},
                "blue_hour": {"morning": {"begin": null, "end": null}, "evening": {"begin": null, "end": 1790475970}},
                "solar_position": {"solar_noon_altitude": 50}
            }]}
            """
        let fixture = SunriseSunsetFixtures.Fixture(timeZone: "America/Los_Angeles", json: json)

        #expect(throws: SolarDayError.inconsistentPhases) {
            try solarDay(from: fixture)
        }
    }

    /// St. Petersburg's June has no astronomical twilight, San Francisco's day has every field, and
    /// Dubai's zone leaves a day there with no solar noon.
    @Test(arguments: [SunriseSunsetFixtures.stPetersburg, SunriseSunsetFixtures.sanFrancisco, SunriseSunsetFixtures.sanFranciscoInDubai])
    func recordsSurviveTheCachesRoundTrip(fixture: SunriseSunsetFixtures.Fixture) throws {
        let records = try fixture.records()
        let data = try SolarDayRecord.makeEncoder().encode(records)

        #expect(try SolarDayRecord.makeDecoder().decode([SolarDayRecord].self, from: data) == records)
    }

    /// Chicago's March 8 has a moonset but no moonrise, so the waning moon is up from midnight until it sets.
    @Test func aDayWithOnlyAMoonsetHasTheMoonUpUntilIt() throws {
        let day = try solarDay(from: SunriseSunsetFixtures.chicagoSpringForward)

        #expect(day.moonUp == [DateInterval(start: day.dayStart, end: Date(timeIntervalSince1970: 1_772_979_269))])
    }

    /// Windowed to Tokyo, San Francisco's golden hour begins seconds after midnight on January 28 and
    /// again seconds before the next, which the API has no room for, so the days' crossings don't chain.
    @Test(arguments: ["2026-01-28", "2026-01-29"])
    func aCrossingTheApiLeavesOutDoesntFailTheDaysBesideIt(date: String) throws {
        let fixture = SunriseSunsetFixtures.sanFranciscoInTokyoAcrossMidnight

        let day = try fixture.day(on: date, from: fixture.records())

        #expect(day.phaseSequence.contains(.daylight))
    }

    @Test func aDayWithoutASolarNoonStillDraws() throws {
        let days = try SunriseSunsetFixtures.sanFranciscoInDubai.days()

        #expect(days.map(\.phaseSequence.count) == [7, 7, 7])
    }

    /// As through a polar summer, where only the altitude says it's daylight.
    @Test func aDayWithoutChangesOrASolarNoonTakesTheDayBefores() throws {
        let calendar = CalendarMonth.gregorian(in: .gmt)
        let dayStart = Date(timeIntervalSince1970: 1_782_000_000)
        let records = [
            StubSunriseSunsetFetcher.daylight(on: "2026-06-20"),
            StubSunriseSunsetFetcher.daylight(on: "2026-06-21", noonAltitude: nil)
        ]

        let day = try SolarDayRecord.solarDay(from: records, calendar: calendar, dayStart: dayStart, dayEnd: dayStart.addingTimeInterval(86400))

        #expect(day.phaseSequence == [.daylight])
    }

    /// The fixture's middle day.
    private func solarDay(from fixture: SunriseSunsetFixtures.Fixture) throws -> SolarDay {
        let records = try fixture.records()
        return try fixture.day(on: records[records.count / 2].date, from: records)
    }
}
