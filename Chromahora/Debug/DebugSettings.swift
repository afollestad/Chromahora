//
//  DebugSettings.swift
//  Chromahora
//

#if DEBUG
import Foundation
import Observation

/// Overrides for states the app otherwise only reaches by chance, like a stalled
/// network or 3 AM. Launch arguments seed them, so scripts reach them without a tap,
/// and nothing is persisted, so an override can't outlive the session that set it.
@Observable
final class DebugSettings {
    /// How `DebugSolarDayProvider` treats each request.
    enum ProviderMode: String, CaseIterable, Identifiable {
        case live
        case slow
        case hang
        case fail

        var id: Self { self }

        var title: String {
            switch self {
            case .live: "Live"
            case .slow: "Slow"
            case .hang: "Never answers"
            case .fail: "Always fails"
            }
        }
    }

    /// Where `DebugWeatherProvider` gets forecasts.
    enum WeatherMode: String, CaseIterable, Identifiable {
        case live
        case mock
        case off

        var id: Self { self }

        var title: String {
            switch self {
            case .live: "Live"
            case .mock: "Mock day"
            case .off: "None"
            }
        }
    }

    var providerMode: ProviderMode
    var weatherMode: WeatherMode
    /// Replaces the app's provider with a fixed day shape, like a high-latitude day.
    var scenario: MockScenario?
    /// Stands in for the clock everywhere the app asks what time it is.
    var nowOverride: Date?
    /// Stands in for wherever the place provider would put the device.
    var placeOverride: Place?
    /// The town `placeOverride` lies in, or nil to look it up.
    var placeOverrideTown: String?
    /// A place chosen at launch, as if picked from the location sheet.
    var chosenPlace: Place?
    var opensPanelOnLaunch: Bool
    #if os(iOS)
    /// The page beside the timeline the app opens on, since `simctl` can't swipe to it. The
    /// phone's alone, since the watch has no page beside its timeline.
    var initialPane: DayPager.Pane
    /// What the toolbar opens on launch, since `simctl` can't tap to it.
    var initialPresentation: DayToolbar.Presentation?
    #elseif os(watchOS)
    /// The card the watch opens on, since `simctl` can't turn the Crown to it.
    var initialCard: WatchCard
    #endif
    /// The app's sun-time cache, which the drawer summarizes and clears.
    var cache: SolarDayCache?
    /// The app's place provider, whose stored fix the drawer can forget.
    var devicePlaces: DevicePlaceProvider?
    /// The app's forecast cache, whose latest request the drawer shows, and which it clears.
    var forecastCache: ForecastCache?

    /// Reads `-DebugProviderMode`, `-DebugScenario`, `-DebugWeather`, `-DebugNow`, `-DebugPlace`,
    /// `-DebugChosenPlace`, `-DebugPanel`, `-DebugPane`, `-DebugSheet` and `-DebugCard` from
    /// `arguments`, ignoring values it can't parse. `-DebugNow` is the device's local time, as in
    /// `2026-09-16T03:00:00`, even beside a chosen place in another zone. `-DebugPlace` is as in
    /// `59.9N,30.3E`, or `59.9N,30.3E,St. Petersburg` to name its town without a lookup.
    /// `-DebugChosenPlace` adds a zone and a name, as in `35.0N,135.8E,Asia/Tokyo,Kyoto`,
    /// `-DebugPane` is `timeline` or `details`, `-DebugSheet` is `location` or `calendar`, and the
    /// watch's `-DebugCard` is `summary`, `morning`, `evening` or `details`.
    init(arguments: [String: Any] = [:], timeZone: TimeZone = .current) {
        providerMode = (arguments["DebugProviderMode"] as? String).flatMap(ProviderMode.init(rawValue:)) ?? .live
        scenario = (arguments["DebugScenario"] as? String).flatMap(MockScenario.init(rawValue:))
        weatherMode = (arguments["DebugWeather"] as? String).flatMap(WeatherMode.init(rawValue:)) ?? .live
        nowOverride = (arguments["DebugNow"] as? String).flatMap { Self.localDate(from: $0, in: timeZone) }
        let pinned = (arguments["DebugPlace"] as? String)?.split(separator: ",", maxSplits: 2).map(String.init) ?? []
        placeOverride = Self.place(from: pinned.prefix(2).joined(separator: ","))
        placeOverrideTown = pinned.dropFirst(2).first?.trimmingCharacters(in: .whitespaces)
        chosenPlace = (arguments["DebugChosenPlace"] as? String).flatMap(Self.chosenPlace(from:))
        opensPanelOnLaunch = (arguments["DebugPanel"] as? String).map(Self.isTrue) ?? false
        #if os(iOS)
        initialPane = (arguments["DebugPane"] as? String).flatMap(DayPager.Pane.init(rawValue:)) ?? .timeline
        initialPresentation = (arguments["DebugSheet"] as? String).flatMap(DayToolbar.Presentation.init(rawValue:))
        #elseif os(watchOS)
        initialCard = (arguments["DebugCard"] as? String).flatMap(WatchCard.init(rawValue:)) ?? .summary
        #endif
    }

    /// Settings from this process's launch arguments. Only the argument domain is read, so
    /// nothing a previous session wrote to `UserDefaults` can switch an override on.
    static func fromLaunchArguments() -> DebugSettings {
        DebugSettings(arguments: UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain))
    }

    private nonisolated static func localDate(from string: String, in timeZone: TimeZone) -> Date? {
        let style = Date.ISO8601FormatStyle(timeZone: timeZone)
            .year().month().day()
            .dateTimeSeparator(.standard)
            .time(includingFractionalSeconds: false)
        // The style requires seconds, which are rarely worth typing.
        let withSeconds = string.filter { $0 == ":" }.count == 1 ? string + ":00" : string
        return try? style.parse(withSeconds)
    }

    /// Takes hemisphere letters, as in `33.9S,151.2E`, since the argument domain reads a
    /// value starting with `-` as another argument and drops it. Plain signed degrees
    /// work too, as long as the latitude is north.
    private nonisolated static func place(from string: String) -> Place? {
        let parts = string.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces).uppercased() }
        guard parts.count == 2,
              let latitude = degrees(parts[0], negative: "S", positive: "N"),
              let longitude = degrees(parts[1], negative: "W", positive: "E") else {
            return nil
        }
        return Place(latitude: latitude, longitude: longitude, source: .device)
    }

    /// A place as `place(from:)` reads it, then its zone and name, as in `35.0N,135.8E,Asia/Tokyo,Kyoto`.
    /// Only the coordinates are uppercased, since zones and names are case-sensitive.
    private nonisolated static func chosenPlace(from string: String) -> Place? {
        let parts = string.split(separator: ",", maxSplits: 3).map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count == 4,
              let place = place(from: "\(parts[0]),\(parts[1])"),
              TimeZone(identifier: parts[2]) != nil,
              !parts[3].isEmpty else {
            return nil
        }
        return Place(latitude: place.latitude, longitude: place.longitude, source: .chosen(name: parts[3], timeZone: parts[2]))
    }

    private nonisolated static func degrees(_ text: String, negative: Character, positive: Character) -> Double? {
        guard let last = text.last else {
            return nil
        }
        if last == negative || last == positive {
            return Double(text.dropLast()).map { last == negative ? -$0 : $0 }
        }
        return Double(text)
    }

    private nonisolated static func isTrue(_ string: String) -> Bool {
        ["yes", "true", "1"].contains(string.lowercased())
    }
}
#endif
