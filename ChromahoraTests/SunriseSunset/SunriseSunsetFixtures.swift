//
//  SunriseSunsetFixtures.swift
//  ChromahoraTests
//

import Foundation
import Testing
@testable import Chromahora

/// Responses from sunrise-sunset.org's v2 API, fetched in September 2026 with `time_format=unix`
/// and a one-day range, trimmed to the fields the app reads.
enum SunriseSunsetFixtures {
    struct Fixture {
        /// The zone the request windowed its day to.
        let timeZone: String
        let json: String

        func records() throws -> [SolarDayRecord] {
            try SunriseSunsetClient.records(from: Data(json.utf8))
        }

        /// Every day the response holds, each from midnight to midnight in the zone it was windowed to.
        func days() throws -> [SolarDay] {
            let records = try records()
            return try records.map { try day(on: $0.date, from: records) }
        }

        /// The day `date` names, as in `2026-09-26`, from `records`.
        func day(on date: String, from records: [SolarDayRecord]) throws -> SolarDay {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = try #require(TimeZone(identifier: timeZone))
            let parts = date.split(separator: "-").compactMap { Int($0) }
            let dayStart = try #require(calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])))
            let dayEnd = try #require(calendar.date(byAdding: .day, value: 1, to: dayStart))
            return try SolarDayRecord.solarDay(from: records, calendar: calendar, dayStart: dayStart, dayEnd: dayEnd)
        }
    }

    /// San Francisco on September 26, a typical day.
    static let sanFrancisco = Fixture(
        timeZone: "America/Los_Angeles",
        json: """
            {
                "tzid": "America/Los_Angeles",
                "lat": 37.8,
                "lng": -122.4,
                "days": [
                    {
                        "date": "2026-09-26",
                        "sunrise": 1790431261,
                        "sunset": 1790474402,
                        "golden_hour": {
                            "morning": {"begin": 1790430299, "end": 1790433343},
                            "evening": {"begin": 1790472323, "end": 1790475363}
                        },
                        "blue_hour": {
                            "morning": {"begin": 1790429690, "end": 1790430299},
                            "evening": {"begin": 1790475363, "end": 1790475970}
                        },
                        "solar_position": {"solar_noon_altitude": 50.71},
                        "astronomical_twilight_begin": 1790426005,
                        "astronomical_twilight_end": 1790479647,
                        "moonrise": 1790474010,
                        "moonset": 1790431250,
                        "moon_phase": "Full Moon",
                        "moon_illumination": 99.92
                    }
                ]
            }
            """
    )

    /// San Francisco on September 26 windowed to Tokyo's day, so the evening's crossings come before the morning's.
    static let sanFranciscoInTokyo = Fixture(
        timeZone: "Asia/Tokyo",
        json: """
            {
                "tzid": "Asia/Tokyo",
                "lat": 37.8,
                "lng": -122.4,
                "days": [
                    {
                        "date": "2026-09-26",
                        "sunrise": 1790431261,
                        "sunset": 1790388095,
                        "golden_hour": {
                            "morning": {"begin": 1790430299, "end": 1790433343},
                            "evening": {"begin": 1790386017, "end": 1790389056}
                        },
                        "blue_hour": {
                            "morning": {"begin": 1790429690, "end": 1790430299},
                            "evening": {"begin": 1790389056, "end": 1790389664}
                        },
                        "solar_position": {"solar_noon_altitude": 51.1},
                        "astronomical_twilight_begin": 1790426005,
                        "astronomical_twilight_end": 1790393344,
                        "moonrise": 1790386121,
                        "moonset": 1790431250,
                        "moon_phase": "Full Moon",
                        "moon_illumination": 99.57
                    }
                ]
            }
            """
    )

    /// Reykjavík on December 21: golden hour from 10:30 to 16:21, with no daylight.
    static let reykjavik = Fixture(
        timeZone: "Atlantic/Reykjavik",
        json: """
            {
                "tzid": "Atlantic/Reykjavik",
                "lat": 64.1,
                "lng": -21.9,
                "days": [
                    {
                        "date": "2026-12-21",
                        "sunrise": 1797852082,
                        "sunset": 1797867002,
                        "golden_hour": {
                            "morning": {"begin": 1797848966, "end": null},
                            "evening": {"begin": null, "end": 1797870118}
                        },
                        "blue_hour": {
                            "morning": {"begin": 1797847345, "end": 1797848966},
                            "evening": {"begin": 1797870118, "end": 1797871740}
                        },
                        "solar_position": {"solar_noon_altitude": 2.46},
                        "astronomical_twilight_begin": 1797839613,
                        "astronomical_twilight_end": 1797879471,
                        "moonrise": 1797856389,
                        "moonset": 1797842411,
                        "moon_phase": "Waxing Gibbous",
                        "moon_illumination": 90.25
                    }
                ]
            }
            """
    )

    /// Trondheim on June 21: golden hour across midnight, with no night or blue hour.
    static let trondheim = Fixture(
        timeZone: "Europe/Oslo",
        json: """
            {
                "tzid": "Europe/Oslo",
                "lat": 63.4,
                "lng": 10.4,
                "days": [
                    {
                        "date": "2026-06-21",
                        "sunrise": 1782003774,
                        "sunset": 1782077851,
                        "golden_hour": {
                            "morning": {"begin": null, "end": 1782010165},
                            "evening": {"begin": 1782071461, "end": null}
                        },
                        "blue_hour": {
                            "morning": {"begin": null, "end": null},
                            "evening": {"begin": null, "end": null}
                        },
                        "solar_position": {"solar_noon_altitude": 50.04},
                        "astronomical_twilight_begin": null,
                        "astronomical_twilight_end": null,
                        "moonrise": 1782039323,
                        "moonset": 1781996505,
                        "moon_phase": "First Quarter",
                        "moon_illumination": 44.82
                    }
                ]
            }
            """
    )

    /// Tromsø on December 10: blue, golden and blue again, with no sunrise.
    static let tromso = Fixture(
        timeZone: "Europe/Oslo",
        json: """
            {
                "tzid": "Europe/Oslo",
                "lat": 69.7,
                "lng": 19,
                "days": [
                    {
                        "date": "2026-12-10",
                        "sunrise": null,
                        "sunset": null,
                        "golden_hour": {
                            "morning": {"begin": 1796893643, "end": null},
                            "evening": {"begin": null, "end": 1796904347}
                        },
                        "blue_hour": {
                            "morning": {"begin": 1796890527, "end": 1796893643},
                            "evening": {"begin": 1796904347, "end": 1796907463}
                        },
                        "solar_position": {"solar_noon_altitude": -2.63},
                        "astronomical_twilight_begin": 1796879826,
                        "astronomical_twilight_end": 1796918160,
                        "moonrise": null,
                        "moonset": null,
                        "moon_phase": "New Moon",
                        "moon_illumination": 1.92
                    }
                ]
            }
            """
    )

    /// Longyearbyen on June 21: midnight sun, with every crossing null.
    static let longyearbyenJune = Fixture(
        timeZone: "Arctic/Longyearbyen",
        json: """
            {
                "tzid": "Arctic/Longyearbyen",
                "lat": 78.2,
                "lng": 15.6,
                "days": [
                    {
                        "date": "2026-06-21",
                        "sunrise": null,
                        "sunset": null,
                        "golden_hour": {
                            "morning": {"begin": null, "end": null},
                            "evening": {"begin": null, "end": null}
                        },
                        "blue_hour": {
                            "morning": {"begin": null, "end": null},
                            "evening": {"begin": null, "end": null}
                        },
                        "solar_position": {"solar_noon_altitude": 35.24},
                        "astronomical_twilight_begin": null,
                        "astronomical_twilight_end": null,
                        "moonrise": 1782037763,
                        "moonset": 1781997426,
                        "moon_phase": "First Quarter",
                        "moon_illumination": 44.82
                    }
                ]
            }
            """
    )

    /// Longyearbyen on December 21: polar night, with every crossing null.
    static let longyearbyenDecember = Fixture(
        timeZone: "Arctic/Longyearbyen",
        json: """
            {
                "tzid": "Arctic/Longyearbyen",
                "lat": 78.2,
                "lng": 15.6,
                "days": [
                    {
                        "date": "2026-12-21",
                        "sunrise": null,
                        "sunset": null,
                        "golden_hour": {
                            "morning": {"begin": null, "end": null},
                            "evening": {"begin": null, "end": null}
                        },
                        "blue_hour": {
                            "morning": {"begin": null, "end": null},
                            "evening": {"begin": null, "end": null}
                        },
                        "solar_position": {"solar_noon_altitude": -11.64},
                        "astronomical_twilight_begin": 1797835016,
                        "astronomical_twilight_end": 1797866061,
                        "moonrise": null,
                        "moonset": null,
                        "moon_phase": "Waxing Gibbous",
                        "moon_illumination": 89.96
                    }
                ]
            }
            """
    )

    /// Chicago on March 8, 2026, a 23-hour day.
    static let chicagoSpringForward = Fixture(
        timeZone: "America/Chicago",
        json: """
            {
                "tzid": "America/Chicago",
                "lat": 41.9,
                "lng": -87.6,
                "days": [
                    {
                        "date": "2026-03-08",
                        "sunrise": 1772972029,
                        "sunset": 1773013742,
                        "golden_hour": {
                            "morning": {"begin": 1772971006, "end": 1772974257},
                            "evening": {"begin": 1773011511, "end": 1773014767}
                        },
                        "blue_hour": {
                            "morning": {"begin": 1772970361, "end": 1772971006},
                            "evening": {"begin": 1773014767, "end": 1773015412}
                        },
                        "solar_position": {"solar_noon_altitude": 43.43},
                        "astronomical_twilight_begin": 1772966479,
                        "astronomical_twilight_end": 1773019304,
                        "moonrise": null,
                        "moonset": 1772979269,
                        "moon_phase": "Waning Gibbous",
                        "moon_illumination": 74.46
                    }
                ]
            }
            """
    )

    /// Chicago on November 1, 2026, a 25-hour day.
    static let chicagoFallBack = Fixture(
        timeZone: "America/Chicago",
        json: """
            {
                "tzid": "America/Chicago",
                "lat": 41.9,
                "lng": -87.6,
                "days": [
                    {
                        "date": "2026-11-01",
                        "sunrise": 1793535778,
                        "sunset": 1793573061,
                        "golden_hour": {
                            "morning": {"begin": 1793534706, "end": 1793538162},
                            "evening": {"begin": 1793570678, "end": 1793574132}
                        },
                        "blue_hour": {
                            "morning": {"begin": 1793534038, "end": 1793534706},
                            "evening": {"begin": 1793574132, "end": 1793574800}
                        },
                        "solar_position": {"solar_noon_altitude": 33.5},
                        "astronomical_twilight_begin": 1793530113,
                        "astronomical_twilight_end": 1793578721,
                        "moonrise": 1793596092,
                        "moonset": 1793559952,
                        "moon_phase": "Last Quarter",
                        "moon_illumination": 51.17
                    }
                ]
            }
            """
    )
}
