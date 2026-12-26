//
//  DebugWeatherProvider.swift
//  Chromahora
//

#if DEBUG
import Foundation

/// Wraps the app's weather provider so the debug drawer can swap in a mock day or no
/// weather, and prints live failures, which the app otherwise keeps off the screen.
struct DebugWeatherProvider: WeatherProvider {
    let base: any WeatherProvider
    let settings: DebugSettings

    func forecast(from start: Date, to end: Date, at place: Place) async throws -> ForecastRecord.Answer {
        switch settings.weatherMode {
        case .live:
            do {
                return try await base.forecast(from: start, to: end, at: place)
            } catch {
                print("Weather failed: \(error)")
                throw error
            }
        case .mock:
            // On the place's own clock, so a chosen place in another zone gets the mock day's hours.
            var calendar = Calendar.current
            calendar.timeZone = place.timeZone ?? .current
            return try await MockWeatherProvider(calendar: calendar).forecast(from: start, to: end, at: place)
        case .off:
            return ForecastRecord.Answer(askedAt: .now, forecast: Forecast())
        }
    }

    func lastForecast(at place: Place) async -> ForecastRecord.Answer? {
        settings.weatherMode == .live ? await base.lastForecast(at: place) : nil
    }
}
#endif
