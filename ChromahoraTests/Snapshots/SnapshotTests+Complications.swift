//
//  SnapshotTests+Complications.swift
//  ChromahoraTests
//

import SwiftUI
import Testing
import WidgetKit
@testable import Chromahora

/// The watch's complications, every layout of one at a moment, on a watch face's black. Only
/// WidgetKit draws a complication's label along the bezel, so the corner shows its time alone,
/// and the inline one lies flat, in the phone's larger text, which can cut short a line the
/// watch's bezel holds.
extension SnapshotTests {
    /// Each layout's slot on the 46 mm watch, measured in the simulator's face editor: Modular's
    /// circular and middle slots, and Utility's corner and bottom ones. The inline one, which
    /// Utility curves along the bottom, is its slot's width at a line's height.
    private static func complicationSize(_ layout: PhaseComplicationView.Layout) -> CGSize {
        switch layout {
        case .circular: CGSize(width: 53.5, height: 53.5)
        case .corner: CGSize(width: 85, height: 76)
        case .inline: CGSize(width: 187, height: 24)
        case .rectangular: CGSize(width: 176.5, height: 75.5)
        }
    }

    /// The text covers so little of the black screen that the default precision would pass a blank
    /// one. A corner's symbol alone is 0.03% of it.
    private func assertComplicationSnapshot(of view: some View, testName: String = #function, line: UInt = #line) async {
        await assertScreenSnapshot(of: view, precision: 0.9998, testName: testName, line: line)
    }

    // MARK: Moments

    /// The evening's golden hour is next, a countdown away.
    @Test func complicationsThisAfternoon() async throws {
        try await assertComplicationSnapshot(of: complications(at: time(16, 30)))
    }

    /// Golden hour is under way, so they say until when, and the ring counts it down.
    @Test func complicationsDuringGoldenHour() async throws {
        try await assertComplicationSnapshot(of: complications(at: time(18, 30)))
    }

    /// Golden hour began before midnight, where the run starts, so the circle says "Now" with no ring.
    @Test func complicationsDuringGoldenHourPastMidnight() async throws {
        try await assertComplicationSnapshot(of: complications(at: time(month: 6, day: 21, 1), scenario: .goldenNight))
    }

    /// The day's golden and blue hours are over, so the next is tomorrow morning's blue hour.
    @Test func complicationsAfterDark() async throws {
        try await assertComplicationSnapshot(of: complications(at: time(22)))
    }

    /// Night holds through both days, so they name it, and say no golden or blue hour comes.
    @Test func complicationsInPolarNight() async throws {
        try await assertComplicationSnapshot(of: complications(at: time(month: 12, day: 21, 12), scenario: .polarNight))
    }

    @Test func complicationsAtLargestTextSize() async throws {
        try await assertComplicationSnapshot(of: complications(at: time(16, 30)).environment(\.dynamicTypeSize, .accessibility5))
    }

    /// A tinted face draws a complication in one color, so the phase is named as well as dotted.
    @Test func complicationsAccented() async throws {
        try await assertComplicationSnapshot(of: complications(at: time(16, 30)).environment(\.widgetRenderingMode, .accented))
    }

    /// Each layout says, in as much room as it has, that sun times haven't loaded.
    @Test func complicationsUnavailable() async throws {
        try await assertComplicationSnapshot(of: complications(SkyEntry(date: time(16, 30), state: .unavailable)))
    }

    // MARK: Outlook

    /// The evening's golden hour is next, rated great, with Apple Weather's mark.
    @Test func outlookComplicationsThisAfternoon() async throws {
        try await assertComplicationSnapshot(of: outlookComplications(at: time(16, 30)))
    }

    /// The day's golden and blue hours are over, so it rates tomorrow's poor morning.
    @Test func outlookComplicationsAfterDark() async throws {
        try await assertComplicationSnapshot(of: outlookComplications(at: time(22)))
    }

    /// Before the watch app has a forecast, it says none is in yet, with no mark, since no
    /// weather shows.
    @Test func outlookComplicationsWithoutForecast() async throws {
        let now = try time(16, 30)
        let content = content(.typical, at: now, forecastEnd: try time(0))
        await assertComplicationSnapshot(of: outlookComplications(SkyEntry(date: now, state: .loaded(content))))
    }

    /// Golden hour is under way without a forecast, so it says it's on now, not its start.
    @Test func outlookComplicationsWithoutForecastDuringGoldenHour() async throws {
        let now = try time(18, 30)
        let content = content(.typical, at: now, forecastEnd: try time(0))
        await assertComplicationSnapshot(of: outlookComplications(SkyEntry(date: now, state: .loaded(content))))
    }

    @Test func outlookComplicationsAtLargestTextSize() async throws {
        try await assertComplicationSnapshot(of: outlookComplications(at: time(16, 30)).environment(\.dynamicTypeSize, .accessibility5))
    }

    /// A tinted face draws everything in its one color, so the rating reads in words alone.
    @Test func outlookComplicationsAccented() async throws {
        try await assertComplicationSnapshot(of: outlookComplications(at: time(16, 30)).environment(\.widgetRenderingMode, .accented))
    }

    // MARK: Building

    /// Every layout for `scenario`'s day containing `now` and the next, as `SkyLoader` loads them.
    private func complications(at now: Date, scenario: MockScenario = .typical) -> some View {
        complications(SkyEntry(date: now, state: .loaded(content(scenario, at: now))))
    }

    /// The outlook complication for the typical day containing `now` and the next.
    private func outlookComplications(at now: Date) -> some View {
        outlookComplications(SkyEntry(date: now, state: .loaded(content(.typical, at: now))))
    }

    /// The outlook complication, a rectangle only, of `entry` in the phase complication's slot.
    private func outlookComplications(_ entry: SkyEntry) -> some View {
        let size = Self.complicationSize(.rectangular)
        return OutlookComplicationView(entry: entry)
            .frame(width: size.width, height: size.height)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.black)
            .environment(\.colorScheme, .dark)
    }

    /// Every layout of `entry`, each in its slot, with countdowns read from the entry's moment
    /// rather than the real clock.
    private func complications(_ entry: SkyEntry) -> some View {
        VStack(spacing: 24) {
            ForEach(PhaseComplicationView.Layout.allCases, id: \.self) { layout in
                let size = Self.complicationSize(layout)
                PhaseComplicationView(entry: entry, layout: layout)
                    .frame(width: size.width, height: size.height)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
        .environment(\.colorScheme, .dark)
        .environment(\.ticksCountdowns, false)
    }
}
