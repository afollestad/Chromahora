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
    /// How long a place's last answer still has days to show.
    static let retention = TimeInterval(Forecast.days) * 24 * 60 * 60

    private let directory: URL
    /// `Forecast.json` for the app. The widgets throttle in a file of their own, so a request of
    /// theirs that failed or is still out never holds back the app's, nor the app's theirs.
    private let fileName: String

    /// In the app group's container by default, so the widgets see the app's forecasts.
    init(directory: URL = AppGroup.cachesDirectory, fileName: String = "Forecast.json") {
        self.directory = directory
        self.fileName = fileName
    }

    /// The stored record for `key`. A file or record in an older shape reads as none.
    func record(for key: ForecastKey) -> ForecastRecord? {
        records().first { $0.key == key }
    }

    /// The most recent request for any place, for the debug drawer.
    func latestRecord() -> ForecastRecord? {
        records().max { $0.attemptedAt < $1.attemptedAt }
    }

    /// The last answer for `place`, whatever window it was for.
    func lastAnswer(at place: Place) -> ForecastRecord.Answer? {
        records().first { $0.key.isFor(place) }?.lastAnswer
    }

    /// Replaces the record for `record`'s place, whatever window it covered, since only a place's
    /// newest window is asked for again, so `capacity` counts places. A record without an answer
    /// keeps the replaced one's. Drops records and answers past `retention`, and the farthest past
    /// `capacity`. The distance counts either side, like the throttle's, so after a clock is set
    /// back, records from ahead of it can't outlive `retention` or crowd out this one. A failed
    /// write costs no more than a purge.
    func store(_ record: ForecastRecord) {
        func distance(to date: Date) -> TimeInterval {
            abs(date.timeIntervalSince(record.attemptedAt))
        }
        let stored = records()
        var newest = record
        if record.forecast == nil {
            newest.earlierAnswer = stored.first { $0.key.isSamePlace(as: record.key) }?.lastAnswer
        }
        var kept = stored.filter { !$0.key.isSamePlace(as: record.key) && distance(to: $0.attemptedAt) < Self.retention }
        kept.append(newest)
        for index in kept.indices {
            if let earlier = kept[index].earlierAnswer, distance(to: earlier.askedAt) >= Self.retention {
                kept[index].earlierAnswer = nil
            }
        }
        kept.sort { distance(to: $0.attemptedAt) < distance(to: $1.attemptedAt) }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? JSONEncoder().encode(Array(kept.prefix(Self.capacity))).write(to: file, options: .atomic)
    }

    func removeAll() {
        try? FileManager.default.removeItem(at: file)
    }

    /// Drops the records for any place but `places`.
    func removeAll(except places: [Place]) {
        let kept = records().filter { record in places.contains { record.key.isFor($0) } }
        try? JSONEncoder().encode(kept).write(to: file, options: .atomic)
    }

    /// Every stored record. A file in any other shape, including the single record it once held,
    /// reads as empty.
    private func records() -> [ForecastRecord] {
        guard let data = try? Data(contentsOf: file),
              let records = try? JSONDecoder().decode([ForecastRecord].self, from: data) else {
            return []
        }
        return records.filter { $0.formatVersion == ForecastRecord.formatVersion }
    }

    private var file: URL {
        directory.appending(path: fileName)
    }
}
