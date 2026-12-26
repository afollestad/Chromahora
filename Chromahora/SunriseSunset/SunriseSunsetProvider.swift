//
//  SunriseSunsetProvider.swift
//  Chromahora
//

import Foundation

/// Serves days from sunrise-sunset.org a month at a time, through `SolarDayCache`.
///
/// A month is 28 KB and one request, so fetching whole months makes most day changes
/// cache hits. After each answer it prefetches the next month, so crossing into it is too.
final class SunriseSunsetProvider: SolarDayProvider {
    private let fetcher: any SunriseSunsetFetching
    private let cache: SolarDayCache
    private let now: () -> Date
    /// Months being read or fetched, so a quick run of requests in one month shares one fetch.
    private var loads: [Load: Task<Month, any Error>] = [:]
    /// When the API last answered that it's asked too often, and how long it wants to be left alone.
    private var rateLimit: (start: Date, length: TimeInterval)?
    /// The latest prefetch, which tests await instead of waiting on a clock.
    private(set) var lastPrefetch: Task<Void, Never>?

    private struct Load: Hashable {
        let key: SolarMonthKey
        /// Whether to fetch the month even though it's cached.
        var refetches = false
    }

    private struct Month {
        let records: [SolarDayRecord]
        let isFromCache: Bool
    }

    init(fetcher: any SunriseSunsetFetching = SunriseSunsetClient(), cache: SolarDayCache, now: @escaping () -> Date = { .now }) {
        self.fetcher = fetcher
        self.cache = cache
        self.now = now
    }

    /// While it's true, nothing is prefetched, and only a month that isn't cached at all is fetched,
    /// since someone may be waiting for it. It counts on either side of now, so a clock set back
    /// far can't hold it.
    private var isLimited: Bool {
        rateLimit.map { abs(now().timeIntervalSince($0.start)) < $0.length } ?? false
    }

    func solarDay(for date: Date, at place: Place, calendar: Calendar) async throws -> SolarDay {
        let dayStart = calendar.startOfDay(for: date)
        // Where the next day starts, which a day added to this one's start misses by an hour
        // where clocks spring forward at midnight, as Santiago's do, and the day starts at 1 AM.
        let dayEnd = calendar.dateInterval(of: .day, for: dayStart)?.end
            ?? dayStart.addingTimeInterval(24 * 60 * 60)
        let key = SolarMonthKey(place: place, month: CalendarMonth(containing: dayStart, in: calendar.timeZone))

        let month = try await month(Load(key: key))
        prefetch(key.next)
        do {
            return try SolarDayRecord.solarDay(from: month.records, calendar: calendar, dayStart: dayStart, dayEnd: dayEnd)
        } catch where month.isFromCache {
            // The API can leave out a day or send one that doesn't add up, and nothing in the cache expires.
            let records = try await self.month(Load(key: key, refetches: true)).records
            return try SolarDayRecord.solarDay(from: records, calendar: calendar, dayStart: dayStart, dayEnd: dayEnd)
        }
    }

    /// Reads the month from the cache, or fetches and stores it. The work runs in a task
    /// that outlives any one caller, so a cancelled request doesn't cancel a shared fetch.
    private func month(_ load: Load) async throws -> Month {
        if let task = loads[load] {
            return try await task.value
        }
        guard !load.refetches || !isLimited else {
            throw SunriseSunsetError.rateLimited(retryAfter: nil)
        }
        let key = load.key
        let task = Task {
            let cached = await cache.records(for: key)
            if let cached, !load.refetches {
                return Month(records: cached, isFromCache: true)
            }
            let fetched = try await fetch(key)
            // The answer can leave out a day the cached one has.
            let dates = Set(fetched.map(\.date))
            let records = fetched + (cached ?? []).filter { !dates.contains($0.date) }
            try? await cache.store(records, for: key)
            return Month(records: records, isFromCache: false)
        }
        loads[load] = task
        // Cleared once settled, success or failure, so a failure is retried next time.
        defer { loads[load] = nil }
        return try await task.value
    }

    private func fetch(_ key: SolarMonthKey) async throws -> [SolarDayRecord] {
        do {
            return try await fetcher.records(for: key.month, at: Place(tenthsOf: key))
        } catch SunriseSunsetError.rateLimited(let retryAfter) {
            // A minute is a guess, for an answer that doesn't say how long.
            rateLimit = (now(), retryAfter ?? 60)
            throw SunriseSunsetError.rateLimited(retryAfter: retryAfter)
        }
    }

    /// Only once a month has loaded, so a fetch that fails isn't followed by another.
    private func prefetch(_ key: SolarMonthKey) {
        let load = Load(key: key)
        guard loads[load] == nil, !isLimited else {
            return
        }
        lastPrefetch = Task {
            _ = try? await month(load)
        }
    }
}

private extension Place {
    /// The rounded place a key was made from. Its source doesn't reach the API.
    init(tenthsOf key: SolarMonthKey) {
        self.init(latitude: Double(key.latitudeTenths) / 10, longitude: Double(key.longitudeTenths) / 10, source: .device)
    }
}
