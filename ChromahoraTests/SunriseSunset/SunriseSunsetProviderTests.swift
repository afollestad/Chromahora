//
//  SunriseSunsetProviderTests.swift
//  ChromahoraTests
//

import Foundation
import Testing
@testable import Chromahora

/// Held requests are awaited, so a regression that never makes one would hang without the time limit.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct SunriseSunsetProviderTests {
    private let fetcher = StubSunriseSunsetFetcher()
    private let directory = TemporaryDirectory("SunriseSunsetProviderTests")
    private let cache: SolarDayCache
    private let clock = ManualClock(Date(timeIntervalSince1970: 1_790_000_000))
    private let place = Place(latitude: 41.85, longitude: -87.65, source: .device)
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Chicago") ?? .gmt
        return calendar
    }()

    init() {
        cache = SolarDayCache(directory: directory.url)
    }

    private func makeProvider() -> SunriseSunsetProvider {
        SunriseSunsetProvider(fetcher: fetcher, cache: cache, now: { [clock] in clock.now })
    }

    private func date(month: Int, day: Int) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 12)))
    }

    private func month(_ month: Int) -> CalendarMonth {
        CalendarMonth(year: 2026, month: month, timeZone: calendar.timeZone)
    }

    @Test func aCachedMonthIsntFetched() async throws {
        for month in [month(9), month(10)] {
            try await cache.store(StubSunriseSunsetFetcher.daylight(through: month), for: SolarMonthKey(place: place, month: month))
        }
        let provider = makeProvider()

        let day = try await provider.solarDay(for: try date(month: 9, day: 26), at: place, calendar: calendar)
        await provider.lastPrefetch?.value

        #expect(day.dayStart == calendar.startOfDay(for: try date(month: 9, day: 26)))
        #expect(fetcher.requestedMonths.isEmpty)
    }

    @Test func aMissIsFetchedOnceAndStored() async throws {
        let provider = makeProvider()
        _ = try await provider.solarDay(for: try date(month: 9, day: 26), at: place, calendar: calendar)
        _ = try await provider.solarDay(for: try date(month: 9, day: 27), at: place, calendar: calendar)
        await provider.lastPrefetch?.value

        #expect(fetcher.requestedMonths == [month(9), month(10)])
        #expect(await cache.records(for: SolarMonthKey(place: place, month: month(9))) != nil)
    }

    /// Both requests start before the fetch answers, so the second can only join it.
    @Test func requestsInOneMonthShareAFetch() async throws {
        let provider = makeProvider()
        fetcher.holdsResponses = true
        var requests = fetcher.heldRequests.makeAsyncIterator()

        let first = Task { try await provider.solarDay(for: try date(month: 9, day: 26), at: place, calendar: calendar) }
        let second = Task { try await provider.solarDay(for: try date(month: 9, day: 27), at: place, calendar: calendar) }
        let request = try #require(await requests.next())
        request.answer()
        _ = try await first.value
        _ = try await second.value
        // The prefetch of October is held too; answer it so the task finishes.
        try #require(await requests.next()).answer()
        await provider.lastPrefetch?.value

        #expect(fetcher.requestedMonths == [month(9), month(10)])
    }

    /// The API can leave a day out of an answer, or send one no day can be made of, and later
    /// put it right.
    @Test(arguments: [true, false])
    func aCachedMonthThatCantMakeTheDayIsFetchedAgain(isMissing: Bool) async throws {
        let date = try date(month: 9, day: 26)
        let stored = isMissing ? nil : StubSunriseSunsetFetcher.daylight(on: "2026-09-26", nightfall: date)
        try await cache.store(records(for: month(9), replacingTheDayWith: stored), for: SolarMonthKey(place: place, month: month(9)))
        let provider = makeProvider()

        _ = try await provider.solarDay(for: date, at: place, calendar: calendar)
        _ = try await provider.solarDay(for: date, at: place, calendar: calendar)
        await provider.lastPrefetch?.value

        #expect(fetcher.requestedMonths.filter { $0 == month(9) }.count == 1)
    }

    /// The new answer can leave out a day the cached one has.
    @Test func fetchingAMonthAgainLosesNoDay() async throws {
        try await cache.store(records(for: month(9), replacingTheDayWith: nil), for: SolarMonthKey(place: place, month: month(9)))
        let provider = makeProvider()
        fetcher.omittedDays = ["2026-09-20"]
        _ = try await provider.solarDay(for: try date(month: 9, day: 26), at: place, calendar: calendar)
        await provider.lastPrefetch?.value

        fetcher.error = SunriseSunsetError.rateLimited(retryAfter: 30)
        _ = try await provider.solarDay(for: try date(month: 9, day: 20), at: place, calendar: calendar)
        await provider.lastPrefetch?.value

        #expect(fetcher.requestedMonths.filter { $0 == month(9) }.count == 1)
    }

    @Test func aMonthThatCantBeFetchedAgainStays() async throws {
        try await cache.store(records(for: month(9), replacingTheDayWith: nil), for: SolarMonthKey(place: place, month: month(9)))
        let provider = makeProvider()
        fetcher.error = SunriseSunsetError.badResponse(status: 500)

        await #expect(throws: SunriseSunsetError.badResponse(status: 500)) {
            try await provider.solarDay(for: try date(month: 9, day: 26), at: place, calendar: calendar)
        }
        _ = try await provider.solarDay(for: try date(month: 9, day: 20), at: place, calendar: calendar)
        await provider.lastPrefetch?.value
    }

    /// Both read the cached month before either asks for it again.
    @Test func requestsForAnIncompleteMonthShareAFetch() async throws {
        for month in [month(9), month(10)] {
            try await cache.store(records(for: month, replacingTheDayWith: nil), for: SolarMonthKey(place: place, month: month))
        }
        let provider = makeProvider()
        fetcher.holdsResponses = true
        var requests = fetcher.heldRequests.makeAsyncIterator()

        let first = Task { try await provider.solarDay(for: try date(month: 9, day: 26), at: place, calendar: calendar) }
        let second = Task { try await provider.solarDay(for: try date(month: 9, day: 26), at: place, calendar: calendar) }
        let request = try #require(await requests.next())
        request.answer()
        _ = try await first.value
        _ = try await second.value
        await provider.lastPrefetch?.value

        #expect(fetcher.requestedMonths == [month(9)])
    }

    /// Every day of `month`, with `record` in place of September 26's.
    private func records(for month: CalendarMonth, replacingTheDayWith record: SolarDayRecord?) -> [SolarDayRecord] {
        StubSunriseSunsetFetcher.daylight(through: month).compactMap { $0.date == "2026-09-26" ? record : $0 }
    }

    /// August 31's record comes with September's, and March 8 is 23 hours long.
    @Test(arguments: [(9, 1, "2026-08-31"), (3, 9, "2026-03-08")])
    func aDayTakesTheEveningBeforesCrossings(month number: Int, day: Int, before: String) async throws {
        let date = try date(month: number, day: day)
        let sunset = calendar.startOfDay(for: date).addingTimeInterval(30 * 60)
        var records = StubSunriseSunsetFetcher.daylight(through: month(number))
        let index = try #require(records.firstIndex { $0.date == before })
        records[index] = StubSunriseSunsetFetcher.daylight(on: before, sunset: sunset)
        try await cache.store(records, for: SolarMonthKey(place: place, month: month(number)))
        let provider = makeProvider()

        let day = try await provider.solarDay(for: date, at: place, calendar: calendar)
        await provider.lastPrefetch?.value

        #expect(day.sunsets == [sunset])
    }

    @Test func aFailedFetchIsTriedAgain() async throws {
        let provider = makeProvider()
        fetcher.error = SunriseSunsetError.badResponse(status: 500)
        await #expect(throws: SunriseSunsetError.badResponse(status: 500)) {
            try await provider.solarDay(for: try date(month: 9, day: 26), at: place, calendar: calendar)
        }

        fetcher.error = nil
        _ = try await provider.solarDay(for: try date(month: 9, day: 26), at: place, calendar: calendar)
        await provider.lastPrefetch?.value

        #expect(fetcher.requestedMonths == [month(9), month(9), month(10)])
    }

    @Test func aRateLimitedFetchPrefetchesNothing() async throws {
        let provider = makeProvider()
        fetcher.error = SunriseSunsetError.rateLimited(retryAfter: 30)

        await #expect(throws: SunriseSunsetError.rateLimited(retryAfter: 30)) {
            try await provider.solarDay(for: try date(month: 9, day: 26), at: place, calendar: calendar)
        }

        #expect(provider.lastPrefetch == nil)
        #expect(fetcher.requestedMonths == [month(9)])
    }

    /// Shows a day of September, and waits for October's prefetch.
    private func showSeptember(from provider: SunriseSunsetProvider) async throws {
        _ = try await provider.solarDay(for: try date(month: 9, day: 26), at: place, calendar: calendar)
        await provider.lastPrefetch?.value
    }

    /// Every day shown prefetches, so without a pause each page would ask a busy API again.
    @Test func aRateLimitPausesPrefetching() async throws {
        try await cache.store(StubSunriseSunsetFetcher.daylight(through: month(9)), for: SolarMonthKey(place: place, month: month(9)))
        let provider = makeProvider()
        fetcher.error = SunriseSunsetError.rateLimited(retryAfter: 30)

        try await showSeptember(from: provider)
        clock.now += 29
        try await showSeptember(from: provider)
        #expect(fetcher.requestedMonths == [month(10)])

        clock.now += 1
        try await showSeptember(from: provider)
        #expect(fetcher.requestedMonths == [month(10), month(10)])
    }

    @Test func aClockSetBackFarEndsThePause() async throws {
        try await cache.store(StubSunriseSunsetFetcher.daylight(through: month(9)), for: SolarMonthKey(place: place, month: month(9)))
        let provider = makeProvider()
        fetcher.error = SunriseSunsetError.rateLimited(retryAfter: 30)

        try await showSeptember(from: provider)
        clock.now -= 24 * 60 * 60
        try await showSeptember(from: provider)

        #expect(fetcher.requestedMonths == [month(10), month(10)])
    }

    /// The API doesn't always say how long, and neighbors and widgets ask for a missing day over and over.
    @Test func aRateLimitPausesFetchingAMonthAgain() async throws {
        for month in [month(9), month(10)] {
            try await cache.store(records(for: month, replacingTheDayWith: nil), for: SolarMonthKey(place: place, month: month))
        }
        let provider = makeProvider()
        fetcher.error = SunriseSunsetError.rateLimited(retryAfter: nil)

        await #expect(throws: SunriseSunsetError.rateLimited(retryAfter: nil)) { try await showSeptember(from: provider) }
        fetcher.error = nil
        clock.now += 59
        await #expect(throws: SunriseSunsetError.rateLimited(retryAfter: nil)) { try await showSeptember(from: provider) }
        #expect(fetcher.requestedMonths == [month(9)])

        clock.now += 1
        try await showSeptember(from: provider)
        #expect(fetcher.requestedMonths == [month(9), month(9)])
    }

    @Test func aRateLimitStillLetsAMonthNotYetCachedBeAskedFor() async throws {
        let provider = makeProvider()
        fetcher.error = SunriseSunsetError.rateLimited(retryAfter: 30)
        await #expect(throws: SunriseSunsetError.rateLimited(retryAfter: 30)) { try await showSeptember(from: provider) }

        fetcher.error = nil
        try await showSeptember(from: provider)

        #expect(fetcher.requestedMonths == [month(9), month(9)])
    }

    @Test func aRateLimitStillLetsAFetchUnderWayBeShared() async throws {
        try await cache.store(records(for: month(9), replacingTheDayWith: nil), for: SolarMonthKey(place: place, month: month(9)))
        try await cache.store(StubSunriseSunsetFetcher.daylight(through: month(10)), for: SolarMonthKey(place: place, month: month(10)))
        let provider = makeProvider()
        fetcher.holdsResponses = true
        var requests = fetcher.heldRequests.makeAsyncIterator()
        let first = Task { try await showSeptember(from: provider) }
        let request = try #require(await requests.next())
        fetcher.error = SunriseSunsetError.rateLimited(retryAfter: 30)
        await #expect(throws: SunriseSunsetError.rateLimited(retryAfter: 30)) {
            try await provider.solarDay(for: try date(month: 11, day: 10), at: place, calendar: calendar)
        }

        await provider.lastPrefetch?.value
        let second = Task { try await showSeptember(from: provider) }
        // Reads the cache right behind the second request, which has found September lacking once this answers.
        let behind = Task { try await provider.solarDay(for: try date(month: 10, day: 10), at: place, calendar: calendar) }
        _ = try await behind.value
        request.answer()
        try await first.value
        try await second.value

        #expect(fetcher.requestedMonths == [month(9), month(11)])
    }

    @Test func aDayMissingFromTheMonthThrows() async throws {
        let provider = makeProvider()
        fetcher.omittedDays = ["2026-09-26"]

        await #expect(throws: SunriseSunsetError.missingDay) {
            try await provider.solarDay(for: try date(month: 9, day: 26), at: place, calendar: calendar)
        }
        // The month itself loaded, so next month's prefetch started, and it would otherwise
        // store into the directory after the test removes it.
        await provider.lastPrefetch?.value

        #expect(fetcher.requestedMonths == [month(9), month(10)])
    }
}
