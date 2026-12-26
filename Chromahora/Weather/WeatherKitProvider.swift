//
//  WeatherKitProvider.swift
//  Chromahora
//

import CoreLocation
import Foundation
import WeatherKit

/// Reads hourly forecasts from WeatherKit. Every request spends the app's shared monthly
/// quota, so the app only asks through `ThrottledWeatherProvider`.
///
/// The only file that imports WeatherKit: its types have no public initializers, so
/// everything past here works with `WeatherHour`, `WeatherSpell` and `SkyHour`, which tests can build.
struct WeatherKitProvider: WeatherProvider {
    /// WeatherKit loads through the shared URL cache, which would keep every answer on disk, its URL
    /// naming the place, for as long as there's room.
    init() {
        URLCache.shared.removeAllCachedResponses()
        URLCache.shared = URLCache(memoryCapacity: 0, diskCapacity: 0)
    }

    func forecast(from start: Date, to end: Date, at place: Place) async throws -> ForecastRecord.Answer {
        let askedAt = Date.now
        let location = CLLocation(latitude: place.latitude, longitude: place.longitude)
        // WeatherKit leaves out an hour already under way at the start, which rating the small hours needs.
        let hours = try await WeatherService.shared.weather(
            for: location,
            including: .hourly(startDate: SkyHour.start(ofHourContaining: start), endDate: end)
        )
        let window = DateInterval(start: start, end: end)
        let forecast = Forecast(weather: hours.map(WeatherHour.init), sky: hours.map(SkyHour.init), within: window)
        return ForecastRecord.Answer(askedAt: askedAt, forecast: forecast)
    }

    /// WeatherKit's legal attribution as text, which it offers for screens that can't open its
    /// legal page, as the watch can't. Nil when WeatherKit can't be reached.
    static func legalAttributionText() async -> String? {
        try? await WeatherService.shared.attribution.legalAttributionText
    }
}

private extension SkyHour {
    init(_ hour: HourWeather) {
        let clouds = hour.cloudCoverByAltitude
        self.init(
            interval: DateInterval(start: hour.date, duration: Self.duration),
            uvIndex: hour.uvIndex.value,
            lowCloud: clouds.low,
            midCloud: clouds.medium,
            highCloud: clouds.high,
            cloudCover: hour.cloudCover,
            visibility: hour.visibility.converted(to: .meters).value,
            precipitation: SkyCondition(hour.precipitation),
            precipitationChance: hour.precipitationChance,
            windSpeed: hour.wind.speed.converted(to: .metersPerSecond).value
        )
    }
}

private extension WeatherHour {
    init(_ hour: HourWeather) {
        self.init(
            date: hour.date,
            cloudCover: hour.cloudCover,
            precipitation: SkyCondition(hour.precipitation),
            precipitationChance: hour.precipitationChance,
            isFoggy: hour.condition == .foggy
        )
    }
}

private extension SkyCondition {
    init?(_ precipitation: Precipitation) {
        switch precipitation {
        case .none: return nil
        case .rain: self = .rain
        case .snow: self = .snow
        case .sleet: self = .sleet
        case .hail: self = .hail
        case .mixed: self = .mixed
        @unknown default: return nil
        }
    }
}
