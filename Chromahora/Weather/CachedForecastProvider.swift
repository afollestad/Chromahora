//
//  CachedForecastProvider.swift
//  Chromahora
//

import Foundation

/// Answers from the last forecast another process stored for the place, and never asks
/// WeatherKit, so it spends none of the quota. The watch's complications read the watch app's
/// this way, through the app group they share.
///
/// A forecast covers `Forecast.days` days, so any the cache still keeps reaches the hours ahead,
/// whatever window it was asked for.
struct CachedForecastProvider: WeatherProvider {
    /// The cache holds no answer for the place.
    struct NoForecast: Error {}

    let cache: ForecastCache
    /// Tests replace it to age a forecast without waiting.
    var now: () -> Date = { .now }

    func forecast(from start: Date, to end: Date, at place: Place) async throws -> ForecastRecord.Answer {
        guard let answer = await cache.lastAnswer(at: place, now: now()) else {
            throw NoForecast()
        }
        return answer
    }
}
