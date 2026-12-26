//
//  WidgetWeatherTests.swift
//  ChromahoraTests
//

import Foundation
import Testing
@testable import Chromahora

/// Each test writes to its own temporary directory. A request is held, so a regression that waits
/// for it past `patience` would hang without the time limit.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct WidgetWeatherTests {
    private let base = StubWeatherProvider()
    private let directory = TemporaryDirectory("WidgetWeatherTests")
    private let place = Place(latitude: 41.85, longitude: -87.65, source: .device)
    private let now = Date(timeIntervalSince1970: 1_790_000_000)

    private var end: Date {
        now.addingTimeInterval(10 * 24 * 60 * 60)
    }

    private var key: ForecastKey {
        ForecastKey(place: place, start: now, end: end)
    }

    /// The window asked for the day before.
    private var yesterdaysKey: ForecastKey {
        let day: TimeInterval = 24 * 60 * 60
        return ForecastKey(place: place, start: now.addingTimeInterval(-day), end: end.addingTimeInterval(-day))
    }

    private var mock: Forecast {
        Forecast(spells: WeatherSpell.mock(for: now), hours: SkyHour.mock(for: now))
    }

    private var appCache: ForecastCache {
        ForecastCache(directory: directory.url)
    }

    private var widgetCache: ForecastCache {
        ForecastCache(directory: directory.url, fileName: WidgetWeather.cacheFileName)
    }

    /// `patience` never passes by default: it's cancelled once the request answers.
    private func makeWeather(
        sleep: @escaping @Sendable (Duration) async throws -> Void = { _ in try await Task.sleep(for: .seconds(3600)) }
    ) -> WidgetWeather {
        WidgetWeather(base: base, directory: directory.url, now: { [now] in now }, sleep: sleep)
    }

    /// Asks `weather`, or else a new one, as after the widgets' extension relaunches.
    private func ask(_ weather: WidgetWeather? = nil) async throws -> ForecastRecord.Answer {
        try await (weather ?? makeWeather()).forecast(from: now, to: end, at: place)
    }

    @Test func theAppsRecentForecastAnswersWithoutARequest() async throws {
        let askedAt = now.addingTimeInterval(-WidgetWeather.interval + 60)
        await appCache.store(ForecastRecord(key: key, attemptedAt: askedAt, forecast: mock))

        #expect(try await ask() == ForecastRecord.Answer(askedAt: askedAt, forecast: mock))
        #expect(base.requestedPlaces.isEmpty)
    }

    @Test func aStaleForecastIsAskedForAgain() async throws {
        await appCache.store(ForecastRecord(key: key, attemptedAt: now.addingTimeInterval(-WidgetWeather.interval), forecast: Forecast()))
        base.forecast = mock

        #expect(try await ask().forecast == mock)
        #expect(base.requestedPlaces == [place])
    }

    @Test func theNewerOfTheTwoAnswers() async throws {
        await appCache.store(ForecastRecord(key: key, attemptedAt: now.addingTimeInterval(-2 * 60 * 60), forecast: Forecast()))
        await widgetCache.store(ForecastRecord(key: key, attemptedAt: now.addingTimeInterval(-60 * 60), forecast: mock))

        #expect(try await ask().forecast == mock)
        #expect(base.requestedPlaces.isEmpty)
    }

    /// Just past midnight, an answer from just before still covers the widgets' two days.
    @Test func aRecentAnswerForYesterdaysWindowNeedsNoRequest() async throws {
        await appCache.store(ForecastRecord(key: yesterdaysKey, attemptedAt: now.addingTimeInterval(-60 * 60), forecast: mock))

        #expect(try await ask().forecast == mock)
        #expect(base.requestedPlaces.isEmpty)
    }

    /// As the app keeps what it shows: the last answer stands in after a failure, and at the next
    /// reload, while that failure still holds back a request.
    @Test func failuresKeepThePlacesLastAnswer() async throws {
        let last = ForecastRecord.Answer(askedAt: now.addingTimeInterval(-WidgetWeather.interval), forecast: mock)
        await widgetCache.store(ForecastRecord(key: yesterdaysKey, attemptedAt: last.askedAt, forecast: mock))
        base.error = StubError()

        #expect(try await ask() == last)
        #expect(try await ask() == last)
        #expect(base.requestedPlaces == [place])
    }

    /// In either file, since the app may not have been opened since its own.
    @Test(arguments: [true, false])
    func anAnswerADayOldNeverStandsIn(isTheApps: Bool) async throws {
        let dayAgo = now.addingTimeInterval(-24 * 60 * 60)
        let cache = isTheApps ? appCache : widgetCache
        await cache.store(ForecastRecord(key: yesterdaysKey, attemptedAt: dayAgo, forecast: mock))
        base.error = StubError()

        await #expect(throws: StubError.self) {
            try await ask()
        }

        #expect(await cache.record(for: yesterdaysKey) == nil)
    }

    /// A request slower than `patience` leaves the last answer, and goes on to store its own.
    @Test func aSlowRequestLeavesTheLastAnswer() async throws {
        let last = ForecastRecord.Answer(askedAt: now.addingTimeInterval(-WidgetWeather.interval), forecast: mock)
        await appCache.store(ForecastRecord(key: key, attemptedAt: last.askedAt, forecast: mock))
        base.holdsResponses = true
        // Runs out once, or the second ask could fall back on the last answer too.
        let (patience, runOut) = AsyncStream<Void>.makeStream()
        let weather = makeWeather { _ in
            for await _ in patience {
                return
            }
        }

        runOut.yield()
        #expect(try await ask(weather) == last)

        var requests = base.heldRequests.makeAsyncIterator()
        await requests.next()?.answer(Forecast())
        // Returns only once the answer is stored, or it would be written after the directory is removed.
        #expect(try await ask(weather).forecast == Forecast())
        #expect(await widgetCache.record(for: key)?.forecast == Forecast())
    }

    /// The widgets' failure throttles them alone, so the app still asks on its next visit.
    @Test func aFailureLeavesTheAppsRecordAlone() async throws {
        base.error = StubError()

        await #expect(throws: StubError.self) {
            try await ask()
        }

        #expect(await appCache.record(for: key) == nil)
        #expect(await widgetCache.record(for: key)?.forecast == nil)
        #expect(await widgetCache.record(for: key) != nil)
    }
}
