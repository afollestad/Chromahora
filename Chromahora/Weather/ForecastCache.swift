//
//  ForecastCache.swift
//  Chromahora
//

import Foundation

/// Identifies a forecast: the place's rounded coordinates and the window it covers. The
/// place's source doesn't matter, since the forecast doesn't.
nonisolated struct ForecastKey: Hashable, Codable, Sendable {
    let latitudeTenths: Int
    let longitudeTenths: Int
    let start: Date
    let end: Date

    init(place: Place, start: Date, end: Date) {
        latitudeTenths = place.latitudeTenths
        longitudeTenths = place.longitudeTenths
        self.start = start
        self.end = end
    }

    func isFor(_ place: Place) -> Bool {
        latitudeTenths == place.latitudeTenths && longitudeTenths == place.longitudeTenths
    }

    func isSamePlace(as other: ForecastKey) -> Bool {
        latitudeTenths == other.latitudeTenths && longitudeTenths == other.longitudeTenths
    }
}

/// The last request made for a forecast, and its answer.
nonisolated struct ForecastRecord: Codable, Equatable, Sendable {
    /// A forecast, and when it was asked for.
    struct Answer: Codable, Equatable, Sendable {
        let askedAt: Date
        let forecast: Forecast
    }

    /// Bump it when the record's shape changes. Stored and required, so a record in any other
    /// shape reads as none, even one whose missing answer would decode as nil and read as a failure.
    static let formatVersion = 4

    let formatVersion: Int
    let key: ForecastKey
    let attemptedAt: Date
    /// Nil while the request is out, and after it failed.
    let forecast: Forecast?
    /// The place's last answer before a request without one, whatever window it was for.
    fileprivate(set) var earlierAnswer: Answer?

    init(key: ForecastKey, attemptedAt: Date, forecast: Forecast?) {
        formatVersion = Self.formatVersion
        self.key = key
        self.attemptedAt = attemptedAt
        self.forecast = forecast
    }

    /// The newest answer the place has: this request's, or else an earlier one's.
    var lastAnswer: Answer? {
        forecast.map { Answer(askedAt: attemptedAt, forecast: $0) } ?? earlierAnswer
    }
}

/// The last forecast request for each place, on disk, so `ThrottledWeatherProvider` holds its pace
/// across relaunches and while the person switches between places, and the place's last answer,
/// which shows while a request is out and after one fails. It lives in Caches, where the system may
/// purge it, at the cost of a request and that answer for each place.
actor ForecastCache {
    /// Room for the device's place and every recent place, so switching among them within the
    /// throttle's interval never asks again.
    static let capacity = 6
    /// How long a forecast is kept, and shown while no newer one arrives. Apple's developer agreement
    /// allows storing WeatherKit data only for a limited time.
    static let retention: TimeInterval = 24 * 60 * 60

    private let directory: URL
    /// `Forecast.json` for the app. The widgets throttle in a file of their own, so a request of
    /// theirs that failed or is still out never holds back the app's, nor the app's theirs.
    private let fileName: String

    /// In the app group's container by default, so the widgets see the app's forecasts.
    init(directory: URL = AppGroup.cachesDirectory, fileName: String = "Forecast.json") {
        self.directory = directory
        self.fileName = fileName
    }

    /// Whether something from `date` is past `retention` at `now`. The distance counts either side,
    /// like the throttle's, so after a clock is set back, records from ahead of it can't outlive
    /// `retention` or crowd out new ones.
    static func isExpired(_ date: Date, at now: Date) -> Bool {
        distance(from: date, to: now) >= retention
    }

    /// The stored record for `key`. A file or record in an older shape reads as none.
    func record(for key: ForecastKey) -> ForecastRecord? {
        records().first { $0.key == key }
    }

    /// The most recent request for any place, for the debug drawer.
    func latestRecord() -> ForecastRecord? {
        records().max { $0.attemptedAt < $1.attemptedAt }
    }

    /// The last answer for `place`, whatever window it was for. Deletes any past `retention` first,
    /// since a file can go days without a request to store.
    func lastAnswer(at place: Place, now: Date) -> ForecastRecord.Answer? {
        prune(now: now).first { $0.key.isFor(place) }?.lastAnswer
    }

    /// Replaces the record for `record`'s place, whatever window it covered, since only a place's
    /// newest window is asked for again, so `capacity` counts places. A record without an answer
    /// keeps the replaced one's. Drops records and answers past `retention`, and the farthest past
    /// `capacity`. A failed write costs no more than a purge.
    func store(_ record: ForecastRecord) {
        let stored = records()
        var newest = record
        if record.forecast == nil {
            newest.earlierAnswer = stored.first { $0.key.isSamePlace(as: record.key) }?.lastAnswer
        }
        let others = stored.filter { !$0.key.isSamePlace(as: record.key) }
        let kept = Self.unexpired(others + [newest], at: record.attemptedAt).sorted {
            Self.distance(from: $0.attemptedAt, to: record.attemptedAt) < Self.distance(from: $1.attemptedAt, to: record.attemptedAt)
        }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        write(Array(kept.prefix(Self.capacity)))
    }

    /// Deletes what's past `retention` and returns the rest.
    @discardableResult
    func prune(now: Date) -> [ForecastRecord] {
        // A file that can't be opened, as before the device's first unlock, may still hold good ones.
        guard let data = try? Data(contentsOf: file) else {
            return []
        }
        let stored = Self.records(in: data)
        let kept = Self.unexpired(stored, at: now)
        if kept.isEmpty {
            // Also clears a file in an older version's shape, which decodes as empty.
            removeAll()
        } else if kept != stored {
            write(kept)
        }
        return kept
    }

    func removeAll() {
        try? FileManager.default.removeItem(at: file)
    }

    /// Drops the records for any place but `places`.
    func removeAll(except places: [Place]) {
        write(records().filter { record in places.contains { record.key.isFor($0) } })
    }

    private static func distance(from date: Date, to other: Date) -> TimeInterval {
        abs(date.timeIntervalSince(other))
    }

    /// `records` without the ones past `retention`, nor an earlier answer that is.
    private static func unexpired(_ records: [ForecastRecord], at now: Date) -> [ForecastRecord] {
        records.filter { !isExpired($0.attemptedAt, at: now) }.map { record in
            var record = record
            if let earlier = record.earlierAnswer, isExpired(earlier.askedAt, at: now) {
                record.earlierAnswer = nil
            }
            return record
        }
    }

    private func write(_ records: [ForecastRecord]) {
        try? JSONEncoder().encode(records).write(to: file, options: .atomic)
    }

    private func records() -> [ForecastRecord] {
        (try? Data(contentsOf: file)).map(Self.records(in:)) ?? []
    }

    /// Every record in a file's `data`. Any other shape, including the single record it once held,
    /// reads as empty.
    private static func records(in data: Data) -> [ForecastRecord] {
        let records = (try? JSONDecoder().decode([ForecastRecord].self, from: data)) ?? []
        return records.filter { $0.formatVersion == ForecastRecord.formatVersion }
    }

    private var file: URL {
        directory.appending(path: fileName)
    }
}
