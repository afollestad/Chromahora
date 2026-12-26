//
//  SunriseSunsetFixtures+Neighbors.swift
//  ChromahoraTests
//

import Foundation

/// Three days in a row, fetched in December 2026, whose crossings, or solar noon, fall near midnight.
extension SunriseSunsetFixtures {
    /// Paris on July 10–12: astronomical dusk falls an hour after midnight.
    static let paris = Fixture(
        timeZone: "Europe/Paris",
        json: """
            {"days": [
                {
                    "date": "2026-07-10", "sunrise": 1783655865, "sunset": 1783713202,
                    "golden_hour": {"morning": {"begin": 1783654382, "end": 1783658803}, "evening": {"begin": 1783710270, "end": 1783714679}},
                    "blue_hour": {"morning": {"begin": 1783653387, "end": 1783654382}, "evening": {"begin": 1783714679, "end": 1783715670}},
                    "solar_position": {"solar_noon_altitude": 63.29},
                    "astronomical_twilight_begin": 1783644305, "astronomical_twilight_end": 1783724592,
                    "moonrise": 1783640469, "moonset": 1783699701, "moon_phase": "Waning Crescent", "moon_illumination": 22.1
                },
                {
                    "date": "2026-07-11", "sunrise": 1783742321, "sunset": 1783799560,
                    "golden_hour": {"morning": {"begin": 1783740843, "end": 1783745253}, "evening": {"begin": 1783796636, "end": 1783801033}},
                    "blue_hour": {"morning": {"begin": 1783739852, "end": 1783740843}, "evening": {"begin": 1783801033, "end": 1783802020}},
                    "solar_position": {"solar_noon_altitude": 63.16},
                    "astronomical_twilight_begin": 1783730929, "astronomical_twilight_end": 1783810789,
                    "moonrise": 1783728884, "moonset": 1783791127, "moon_phase": "Waning Crescent", "moon_illumination": 13.09
                },
                {
                    "date": "2026-07-12", "sunrise": 1783828779, "sunset": 1783885916,
                    "golden_hour": {"morning": {"begin": 1783827306, "end": 1783831704}, "evening": {"begin": 1783882999, "end": 1783887384}},
                    "blue_hour": {"morning": {"begin": 1783826319, "end": 1783827306}, "evening": {"begin": 1783887384, "end": 1783888366}},
                    "solar_position": {"solar_noon_altitude": 63.02},
                    "astronomical_twilight_begin": 1783817549, "astronomical_twilight_end": 1783896990,
                    "moonrise": 1783818160, "moonset": 1783881897, "moon_phase": "Waning Crescent", "moon_illumination": 6.07
                }
            ]}
            """
    )

    /// St. Petersburg on June 20–22: blue hour ends nine minutes after midnight.
    static let stPetersburg = Fixture(
        timeZone: "Europe/Moscow",
        json: """
            {"days": [
                {
                    "date": "2026-06-20", "sunrise": 1781915732, "sunset": 1781983519,
                    "golden_hour": {"morning": {"begin": 1781912644, "end": 1781920491}, "evening": {"begin": 1781978758, "end": 1781986609}},
                    "blue_hour": {"morning": {"begin": 1781909511, "end": 1781912644}, "evening": {"begin": 1781986609, "end": 1781989749}},
                    "solar_position": {"solar_noon_altitude": 53.54},
                    "astronomical_twilight_begin": null, "astronomical_twilight_end": null,
                    "moonrise": 1781942373, "moonset": 1781905094, "moon_phase": "First Quarter", "moon_illumination": 33.98
                },
                {
                    "date": "2026-06-21", "sunrise": 1782002141, "sunset": 1782069932,
                    "golden_hour": {"morning": {"begin": 1781999050, "end": 1782006901}, "evening": {"begin": 1782065172, "end": 1782073022}},
                    "blue_hour": {"morning": {"begin": 1781995910, "end": 1781999050}, "evening": {"begin": 1782073022, "end": 1782076162}},
                    "solar_position": {"solar_noon_altitude": 53.54},
                    "astronomical_twilight_begin": null, "astronomical_twilight_end": null,
                    "moonrise": 1782034266, "moonset": 1781991515, "moon_phase": "First Quarter", "moon_illumination": 44.39
                },
                {
                    "date": "2026-06-22", "sunrise": 1782088555, "sunset": 1782156340,
                    "golden_hour": {"morning": {"begin": 1782085464, "end": 1782093315}, "evening": {"begin": 1782151581, "end": 1782159427}},
                    "blue_hour": {"morning": {"begin": 1782082325, "end": 1782085464}, "evening": {"begin": 1782159427, "end": 1782162558}},
                    "solar_position": {"solar_noon_altitude": 53.53},
                    "astronomical_twilight_begin": null, "astronomical_twilight_end": null,
                    "moonrise": 1782125953, "moonset": 1782077910, "moon_phase": "First Quarter", "moon_illumination": 54.71
                }
            ]}
            """
    )

    /// Fairbanks on June 20–22: each sunset falls 46 minutes after midnight.
    static let fairbanksJune = Fixture(
        timeZone: "America/Anchorage",
        json: """
            {"days": [
                {
                    "date": "2026-06-20", "sunrise": 1781953125, "sunset": 1782031581,
                    "golden_hour": {"morning": {"begin": null, "end": 1781960949}, "evening": {"begin": 1782023752, "end": null}},
                    "blue_hour": {"morning": {"begin": null, "end": null}, "evening": {"begin": null, "end": null}},
                    "solar_position": {"solar_noon_altitude": 48.64},
                    "astronomical_twilight_begin": null, "astronomical_twilight_end": null,
                    "moonrise": 1781987443, "moonset": 1781948491, "moon_phase": "First Quarter", "moon_illumination": 38.74
                },
                {
                    "date": "2026-06-21", "sunrise": 1782039532, "sunset": 1782117986,
                    "golden_hour": {"morning": {"begin": null, "end": 1782047361}, "evening": {"begin": 1782110163, "end": null}},
                    "blue_hour": {"morning": {"begin": null, "end": null}, "evening": {"begin": null, "end": null}},
                    "solar_position": {"solar_noon_altitude": 48.64},
                    "astronomical_twilight_begin": null, "astronomical_twilight_end": null,
                    "moonrise": 1782079884, "moonset": 1782034289, "moon_phase": "First Quarter", "moon_illumination": 49.15
                },
                {
                    "date": "2026-06-22", "sunrise": 1782125954, "sunset": 1782204377,
                    "golden_hour": {"morning": {"begin": null, "end": 1782133777}, "evening": {"begin": 1782196568, "end": null}},
                    "blue_hour": {"morning": {"begin": null, "end": null}, "evening": {"begin": null, "end": null}},
                    "solar_position": {"solar_noon_altitude": 48.63},
                    "astronomical_twilight_begin": null, "astronomical_twilight_end": null,
                    "moonrise": 1782172209, "moonset": 1782120100, "moon_phase": "First Quarter", "moon_illumination": 59.3
                }
            ]}
            """
    )

    /// Fairbanks on July 14–16: sunset moves from seconds after midnight to minutes before it, so July 15 has two.
    static let fairbanksJuly = Fixture(
        timeZone: "America/Anchorage",
        json: """
            {"days": [
                {
                    "date": "2026-07-14", "sunrise": 1784029826, "sunset": 1784102423,
                    "golden_hour": {"morning": {"begin": null, "end": 1784036127}, "evening": {"begin": 1784096209, "end": null}},
                    "blue_hour": {"morning": {"begin": null, "end": null}, "evening": {"begin": null, "end": null}},
                    "solar_position": {"solar_noon_altitude": 46.76},
                    "astronomical_twilight_begin": null, "astronomical_twilight_end": null,
                    "moonrise": 1784026910, "moonset": 1784020198, "moon_phase": "New Moon", "moon_illumination": 0.33
                },
                {
                    "date": "2026-07-15", "sunrise": 1784116425, "sunset": 1784188635,
                    "golden_hour": {"morning": {"begin": null, "end": 1784122642}, "evening": {"begin": 1784182504, "end": null}},
                    "blue_hour": {"morning": {"begin": null, "end": null}, "evening": {"begin": null, "end": null}},
                    "solar_position": {"solar_noon_altitude": 46.61},
                    "astronomical_twilight_begin": null, "astronomical_twilight_end": null,
                    "moonrise": 1784123462, "moonset": 1784104005, "moon_phase": "New Moon", "moon_illumination": 2.97
                },
                {
                    "date": "2026-07-16", "sunrise": 1784203026, "sunset": 1784274845,
                    "golden_hour": {"morning": {"begin": null, "end": 1784209159}, "evening": {"begin": 1784268796, "end": 1784281378}},
                    "blue_hour": {"morning": {"begin": null, "end": null}, "evening": {"begin": 1784281378, "end": null}},
                    "solar_position": {"solar_noon_altitude": 46.44},
                    "astronomical_twilight_begin": null, "astronomical_twilight_end": null,
                    "moonrise": 1784217710, "moonset": 1784275008, "moon_phase": "Waxing Crescent", "moon_illumination": 8.19
                }
            ]}
            """
    )

    /// San Francisco on January 27–29 windowed to Tokyo, where golden hour moves from seconds after
    /// midnight to a minute before it.
    static let sanFranciscoInTokyoAcrossMidnight = Fixture(
        timeZone: "Asia/Tokyo",
        json: """
            {"days": [
                {
                    "date": "2026-01-27", "sunrise": 1769440686, "sunset": 1769477202,
                    "golden_hour": {"morning": {"begin": 1769439651, "end": 1769442997}, "evening": {"begin": 1769474891, "end": 1769478238}},
                    "blue_hour": {"morning": {"begin": 1769525367, "end": 1769439651}, "evening": {"begin": 1769478238, "end": 1769478883}},
                    "solar_position": {"solar_noon_altitude": 33.65},
                    "astronomical_twilight_begin": 1769521607, "astronomical_twilight_end": 1769482650,
                    "moonrise": 1769455253, "moonset": 1769509233, "moon_phase": "First Quarter", "moon_illumination": 60.47
                },
                {
                    "date": "2026-01-28", "sunrise": 1769527044, "sunset": 1769563669,
                    "golden_hour": {"morning": {"begin": 1769526011, "end": 1769529349}, "evening": {"begin": 1769561364, "end": 1769564702}},
                    "blue_hour": {"morning": {"begin": 1769611727, "end": 1769526011}, "evening": {"begin": 1769564702, "end": 1769565346}},
                    "solar_position": {"solar_noon_altitude": 33.91},
                    "astronomical_twilight_begin": 1769607972, "astronomical_twilight_end": 1769569108,
                    "moonrise": 1769544078, "moonset": 1769600107, "moon_phase": "Waxing Gibbous", "moon_illumination": 71.4
                },
                {
                    "date": "2026-01-29", "sunrise": 1769613400, "sunset": 1769650136,
                    "golden_hour": {"morning": {"begin": 1769698726, "end": 1769615698}, "evening": {"begin": 1769647838, "end": 1769651167}},
                    "blue_hour": {"morning": {"begin": 1769698085, "end": 1769698726}, "evening": {"begin": 1769651167, "end": 1769651810}},
                    "solar_position": {"solar_noon_altitude": 34.17},
                    "astronomical_twilight_begin": 1769694336, "astronomical_twilight_end": 1769655566,
                    "moonrise": 1769633506, "moonset": 1769690725, "moon_phase": "Waxing Gibbous", "moon_illumination": 81.29
                }
            ]}
            """
    )

    /// San Francisco on December 4–6 windowed to Dubai, where solar noon moves across midnight and
    /// the 5th has none.
    static let sanFranciscoInDubai = Fixture(
        timeZone: "Asia/Dubai",
        json: """
            {"days": [
                {
                    "date": "2026-12-04", "sunrise": 1796396954, "sunset": 1796345433,
                    "golden_hour": {"morning": {"begin": 1796395877, "end": 1796399381}, "evening": {"begin": 1796343010, "end": 1796346507}},
                    "blue_hour": {"morning": {"begin": 1796395209, "end": 1796395877}, "evening": {"begin": 1796346507, "end": 1796347174}},
                    "solar_position": {"solar_noon_altitude": 29.88},
                    "astronomical_twilight_begin": 1796391346, "astronomical_twilight_end": 1796351033,
                    "moonrise": 1796382339, "moonset": 1796333659, "moon_phase": "Waning Crescent", "moon_illumination": 19.97
                },
                {
                    "date": "2026-12-05", "sunrise": 1796483407, "sunset": 1796431827,
                    "golden_hour": {"morning": {"begin": 1796482329, "end": 1796485839}, "evening": {"begin": 1796429400, "end": 1796432904}},
                    "blue_hour": {"morning": {"begin": 1796481660, "end": 1796482329}, "evening": {"begin": 1796432904, "end": 1796433572}},
                    "solar_position": {"solar_noon_altitude": null},
                    "astronomical_twilight_begin": 1796477793, "astronomical_twilight_end": 1796437434,
                    "moonrise": 1796472523, "moonset": 1796421597, "moon_phase": "Waning Crescent", "moon_illumination": 12.63
                },
                {
                    "date": "2026-12-06", "sunrise": 1796569860, "sunset": 1796518224,
                    "golden_hour": {"morning": {"begin": 1796568780, "end": 1796572295}, "evening": {"begin": 1796515793, "end": 1796519302}},
                    "blue_hour": {"morning": {"begin": 1796568111, "end": 1796568780}, "evening": {"begin": 1796519302, "end": 1796519971}},
                    "solar_position": {"solar_noon_altitude": 29.76},
                    "astronomical_twilight_begin": 1796564240, "astronomical_twilight_end": 1796523837,
                    "moonrise": 1796562707, "moonset": 1796509700, "moon_phase": "Waning Crescent", "moon_illumination": 6.88
                }
            ]}
            """
    )

    /// Anchorage on June 20–22: the sky gets no darker than a blue hour from 12:46 to 3:16 AM.
    static let anchorageJune = Fixture(
        timeZone: "America/Anchorage",
        json: """
            {"days": [
                {
                    "date": "2026-06-20", "sunrise": 1781958019, "sunset": 1782027739,
                    "golden_hour": {"morning": {"begin": 1781954199, "end": 1781963232}, "evening": {"begin": 1782022525, "end": 1782031561}},
                    "blue_hour": {"morning": {"begin": null, "end": 1781954199}, "evening": {"begin": 1782031561, "end": null}},
                    "solar_position": {"solar_noon_altitude": 52.24},
                    "astronomical_twilight_begin": null, "astronomical_twilight_end": null,
                    "moonrise": 1781988314, "moonset": 1781948512, "moon_phase": "First Quarter", "moon_illumination": 38.74
                },
                {
                    "date": "2026-06-21", "sunrise": 1782044430, "sunset": 1782114149,
                    "golden_hour": {"morning": {"begin": 1782040608, "end": 1782049644}, "evening": {"begin": 1782108936, "end": 1782117968}},
                    "blue_hour": {"morning": {"begin": null, "end": 1782040608}, "evening": {"begin": 1782117968, "end": null}},
                    "solar_position": {"solar_noon_altitude": 52.24},
                    "astronomical_twilight_begin": null, "astronomical_twilight_end": null,
                    "moonrise": 1782080240, "moonset": 1782034774, "moon_phase": "First Quarter", "moon_illumination": 49.15
                },
                {
                    "date": "2026-06-22", "sunrise": 1782130847, "sunset": 1782200553,
                    "golden_hour": {"morning": {"begin": 1782127028, "end": 1782136060}, "evening": {"begin": 1782195344, "end": 1782204364}},
                    "blue_hour": {"morning": {"begin": null, "end": 1782127028}, "evening": {"begin": 1782204364, "end": null}},
                    "solar_position": {"solar_noon_altitude": 52.23},
                    "astronomical_twilight_begin": null, "astronomical_twilight_end": null,
                    "moonrise": 1782172039, "moonset": 1782121030, "moon_phase": "First Quarter", "moon_illumination": 59.3
                }
            ]}
            """
    )

    /// Anchorage on July 7–9: the evening's blue hour starts about 25 minutes after midnight, before an hour of night.
    static let anchorageJuly = Fixture(
        timeZone: "America/Anchorage",
        json: """
            {"days": [
                {
                    "date": "2026-07-07", "sunrise": 1783427798, "sunset": 1783495884,
                    "golden_hour": {"morning": {"begin": 1783424482, "end": 1783432755}, "evening": {"begin": 1783490958, "end": 1783499150}},
                    "blue_hour": {"morning": {"begin": 1783420576, "end": 1783424482}, "evening": {"begin": 1783499150, "end": 1783502804}},
                    "solar_position": {"solar_noon_altitude": 51.3},
                    "astronomical_twilight_begin": null, "astronomical_twilight_end": null,
                    "moonrise": 1783413575, "moonset": 1783465980, "moon_phase": "Last Quarter", "moon_illumination": 49.78
                },
                {
                    "date": "2026-07-08", "sunrise": 1783514301, "sunset": 1783582197,
                    "golden_hour": {"morning": {"begin": 1783511035, "end": 1783519229}, "evening": {"begin": 1783577300, "end": 1783585413}},
                    "blue_hour": {"morning": {"begin": 1783507381, "end": 1783511035}, "evening": {"begin": 1783585413, "end": 1783588860}},
                    "solar_position": {"solar_noon_altitude": 51.19},
                    "astronomical_twilight_begin": null, "astronomical_twilight_end": null,
                    "moonrise": 1783499853, "moonset": 1783558608, "moon_phase": "Last Quarter", "moon_illumination": 38.77
                },
                {
                    "date": "2026-07-09", "sunrise": 1783600808, "sunset": 1783668504,
                    "golden_hour": {"morning": {"begin": 1783597591, "end": 1783605705}, "evening": {"begin": 1783663639, "end": 1783671671}},
                    "blue_hour": {"morning": {"begin": 1783594144, "end": 1783597591}, "evening": {"begin": 1783671671, "end": 1783674941}},
                    "solar_position": {"solar_noon_altitude": 51.07},
                    "astronomical_twilight_begin": null, "astronomical_twilight_end": null,
                    "moonrise": 1783586172, "moonset": 1783651814, "moon_phase": "Waning Crescent", "moon_illumination": 28.01
                }
            ]}
            """
    )
}
