//
//  PhaseComplicationView.swift
//  Chromahora
//

import SwiftUI
import WidgetKit

/// The golden or blue hour under way or next, as a complication on the watch face: when it
/// starts and how long until then, or while one is under way, when it ends. Through a polar night
/// or a midnight sun, the phase that holds instead.
///
/// It carries no credit and no weather, since none of its layouts has room for a credit line;
/// the watch app, a tap away, shows both, and `OutlookComplicationView` the outlook.
struct PhaseComplicationView: View {
    /// The shapes a watch face gives a complication. Named apart from `WidgetFamily`, whose
    /// corner exists only on the watch, so the phone's snapshots reach every one.
    enum Layout: CaseIterable {
        case circular
        case corner
        case inline
        case rectangular
    }

    let entry: SkyEntry
    let layout: Layout

    /// A circular complication's reading as a share of its disc's width, as large as a face's own,
    /// like Heart Rate's "82". The disc measures 46 pt on a 49 mm Ultra's face and 51 pt in Modular
    /// on a 46 mm watch, so fixed sizes that fill one crowd the other's curve.
    private static let circularReadingShare = 0.37

    /// The name over a circular complication's reading and the AM or PM under it, under half its
    /// size as a face's own labels are, so the narrow top and bottom of the disc hold them.
    private static let circularLabelShare = 0.16

    var body: some View {
        Group {
            switch entry.state {
            case .loaded(let content):
                loaded(content.run)
            case .unavailable:
                unavailable
            }
        }
        // The largest a complication's fixed size holds, as for the widgets.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private var now: Date {
        entry.date
    }

    // MARK: Layouts

    @ViewBuilder
    private func loaded(_ run: DayRun) -> some View {
        if let magicHour = run.magicHour(at: now) {
            upcoming(magicHour, in: run)
        } else if let segment = run.segments(from: now).first {
            holding(segment, in: run)
        }
    }

    /// The golden or blue hour under way or next: when it starts, or while under way, when it ends.
    @ViewBuilder
    private func upcoming(_ magicHour: DaySegment, in run: DayRun) -> some View {
        let isUnderWay = magicHour.interval.start <= now
        switch layout {
        case .circular:
            circular(magicHour, isUnderWay: isUnderWay, in: run)
        case .corner:
            Text(isUnderWay ? endText(magicHour, in: run) : run.timeText(magicHour.interval.start))
                .minimumScaleFactor(0.6)
                .widgetCurvesContent()
                .widgetLabel {
                    Text(isUnderWay && magicHour.span.endsInRun ? "\(magicHour.phase.title) until" : magicHour.phase.title)
                        .widgetAccentable()
                }
        case .inline:
            Text("\(magicHour.phase.title) \(isUnderWay ? untilText(magicHour, in: run) : run.timeText(magicHour.interval.start))")
        case .rectangular:
            rectangular(title: magicHour.phase.title, phase: magicHour.phase) {
                if isUnderWay {
                    Text("Now")
                    Text(untilText(magicHour, in: run))
                } else {
                    Text(run.timeText(magicHour.interval.start))
                    WidgetCountdown(date: magicHour.interval.start, now: now)
                }
            }
        }
    }

    /// The phase that holds when neither golden nor blue hour comes before the run ends, as
    /// through a polar night or a midnight sun.
    @ViewBuilder
    private func holding(_ segment: DaySegment, in run: DayRun) -> some View {
        let range = run.rangeText(segment.interval, span: segment.span)
        switch layout {
        case .circular:
            circularDisc { width in
                VStack(spacing: width * 0.04) {
                    Image(systemName: symbolName(for: segment.phase))
                        .font(.system(size: width * Self.circularReadingShare))
                        .foregroundStyle(segment.phase.faceColor)
                        .widgetAccentable()
                        .accessibilityHidden(true)
                    Text(segment.phase.shortTitle)
                        .font(.system(size: width * Self.circularLabelShare, weight: .semibold))
                }
            }
        case .corner:
            Text(segment.phase.shortTitle)
                .minimumScaleFactor(0.6)
                .widgetCurvesContent()
                .widgetLabel {
                    Text(range)
                }
        case .inline:
            Text("\(segment.phase.title) \(range)")
        case .rectangular:
            rectangular(title: segment.phase.title, phase: segment.phase) {
                Text(run.rangeText(segment.interval, span: segment.span, startsLine: true))
                if run.reachesTomorrow {
                    Text("No golden or blue hour")
                }
            }
        }
    }

    /// The phase's name over two lines of when, in the widgets' order: a dot for the phase, which
    /// the name says too, since a tinted face draws the dot in one color.
    private func rectangular(title: String, phase: DayPhase, @ViewBuilder lines: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                PhaseDot(phase: phase)
                Text(title)
                    .font(.headline)
                    .widgetAccentable()
            }
            lines()
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// The short name in the phase's color over its time, large, as a face's own complications
    /// show a reading. While a golden or blue hour is under way, where the run holds both its
    /// ends, a ring in the phase's color shows how much of it is left, moving on with the
    /// timeline's entries, which come every quarter hour while the sky's color shifts. One
    /// under way without a ring says "Now", since an end laid out like this would read as a start.
    @ViewBuilder
    private func circular(_ magicHour: DaySegment, isUnderWay: Bool, in run: DayRun) -> some View {
        if isUnderWay, magicHour.span == .range {
            Gauge(value: share(of: magicHour, leftAt: now)) {
                Text(magicHour.phase.shortTitle)
                    .foregroundStyle(magicHour.phase.faceColor)
                    .widgetAccentable()
            } currentValueLabel: {
                // The ring's middle holds no more than "7:10", and the end of a golden or blue
                // hour under way is never far enough off to mistake its half of the day.
                Text(run.clockText(magicHour.interval.end))
                    .minimumScaleFactor(0.6)
            }
            .gaugeStyle(.accessoryCircular)
            .tint(magicHour.phase.faceColor)
        } else {
            let start = isUnderWay ? nil : magicHour.interval.start
            circularDisc { width in
                // Overlaps the rows' leading, which would push the name and AM or PM into the curve.
                VStack(spacing: width * -0.03) {
                    Text(magicHour.phase.shortTitle)
                        .font(.system(size: width * Self.circularLabelShare, weight: .semibold))
                        .foregroundStyle(magicHour.phase.faceColor)
                        .widgetAccentable()
                    Text(start.map(run.clockText) ?? "Now")
                        .font(.system(size: width * Self.circularReadingShare, weight: .semibold, design: .rounded))
                    if let dayHalf = start.flatMap(run.dayHalfText) {
                        Text(dayHalf)
                            .font(.system(size: width * Self.circularLabelShare, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// The disc behind a circular complication, with `content` sized from its width, inset from
    /// its curve. A long line, like a two-digit hour, shrinks rather than truncate.
    private func circularDisc(@ViewBuilder _ content: @escaping (CGFloat) -> some View) -> some View {
        ZStack {
            AccessoryWidgetBackground()
            GeometryReader { proxy in
                let width = min(proxy.size.width, proxy.size.height)
                content(width)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(width * 0.12)
                    .frame(width: proxy.size.width, height: proxy.size.height)
            }
        }
    }

    /// A symbol for the phase that holds through a polar night or a midnight sun, beside its name,
    /// since a tinted face draws the symbol in one color.
    private func symbolName(for phase: DayPhase) -> String {
        switch phase {
        case .night: "moon.stars.fill"
        case .daylight: "sun.max.fill"
        case .blueHour, .goldenHour: "sun.horizon.fill"
        }
    }

    /// How much of `segment` is still to come at `date`, from 1 as it starts to 0 as it ends.
    private func share(of segment: DaySegment, leftAt date: Date) -> Double {
        guard segment.interval.duration > 0 else {
            return 0
        }
        return min(max(segment.interval.end.timeIntervalSince(date) / segment.interval.duration, 0), 1)
    }

    /// Until when a golden or blue hour under way runs, or where the run can't see its end,
    /// that it runs all day or from when it began.
    private func untilText(_ magicHour: DaySegment, in run: DayRun) -> String {
        run.rangeText(magicHour.interval, span: magicHour.span == .range ? .until : magicHour.span)
    }

    /// When a golden or blue hour under way ends, or "Now" where the run can't see its end, rather
    /// than the run's own end, where the interval stops short.
    private func endText(_ magicHour: DaySegment, in run: DayRun) -> String {
        magicHour.span.endsInRun ? run.timeText(magicHour.interval.end) : "Now"
    }

    @ViewBuilder
    private var unavailable: some View {
        switch layout {
        case .circular:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "sun.horizon")
                    .accessibilityLabel("Sun times will show once they load")
            }
        case .corner:
            Image(systemName: "sun.horizon")
                .accessibilityLabel("Sun times will show once they load")
                .widgetLabel("Sun times loading")
        case .inline:
            Text("Sun times loading")
        case .rectangular:
            // The widgets' note in one row, as their larger glyph would crowd out its words.
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "sun.horizon")
                    .accessibilityHidden(true)
                Text("Sun times will show once they load.")
                    .font(.footnote)
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

#Preview {
    let now = Date.now
    let entry = SkyEntry(date: now, state: .loaded(.preview(at: now)))
    VStack(spacing: 16) {
        ForEach(PhaseComplicationView.Layout.allCases, id: \.self) { layout in
            PhaseComplicationView(entry: entry, layout: layout)
                .frame(width: layout == .rectangular || layout == .inline ? 180 : 50, height: layout == .rectangular ? 60 : 50)
        }
    }
    .padding()
    .background(.black)
    .environment(\.colorScheme, .dark)
}

private extension DaySegment.Span {
    /// Whether a segment with this span ends inside the run, as one cut off by its start still does.
    var endsInRun: Bool {
        self == .range || self == .until
    }
}
