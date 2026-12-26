//
//  DayTimelineOverlay.swift
//  Chromahora
//

import SwiftUI

/// Annotates the sky gradient: an hour ruler on the leading edge, sunrise, sunset, "now"
/// and weather markers, and a label for each phase but night on the trailing edge.
struct DayTimelineOverlay: View {
    let day: SolarDay
    let now: Date
    /// The screen's safe area. The timeline scrolls edge to edge, so this view sees
    /// no insets of its own, and each edge differs by device and orientation.
    let safeAreaInsets: EdgeInsets
    /// The forecast's spells, of any day. Those overlapping this one get a marker each.
    var weather: [WeatherSpell] = []
    /// The outlook session each phase whose label carries one rates, by the phase's start, from
    /// `PhotoOutlook.labelSessions(on:in:hours:)`.
    var phaseSessions: [Date: OutlookSession] = [:]
    /// Whether the cloud band draws the day's cover, which the sky markers then name.
    var showsCloudCover = false
    /// How far short of the trailing edge marker lines stop, so they end at the day panel
    /// rather than showing through its glass. Zero runs them edge to edge.
    var lineTrailingInset: CGFloat = 0

    private let horizontalPadding: CGFloat = 16

    /// Keeps a phase label held at the screen's edge visibly apart from the
    /// navigation bar's glass, and from the home indicator or the sources button.
    private let heldLabelInset: CGFloat = 8

    /// Minimum vertical distance between neighboring labels on the same edge.
    /// Labels that would sit closer than this are moved apart; marker lines stay
    /// put. It leaves a visible gap between stacked capsules, and grows with the labels' text.
    @ScaledMetric(relativeTo: .caption2) private var labelSpacing: CGFloat = 28

    /// Hour labels within this distance of a marker label are hidden so they don't collide.
    @ScaledMetric(relativeTo: .caption2) private var hourLabelClearance: CGFloat = 30

    /// Keeps a phase label visibly apart from a marker label on the same row.
    private let sideBySideGap: CGFloat = 8

    /// Each marker label's width, so a phase label that can land beside it knows
    /// how much of the row is left.
    @State private var markerLabelWidths: [String: CGFloat] = [:]

    private enum MarkerKind {
        /// Sunrise or sunset, by title.
        case event(String)
        case now
        /// A weather spell, with when it runs as the day words it, and whether its icon shows the sun.
        case weather(WeatherSpell, range: String, inDaylight: Bool)
    }

    private struct Marker: Identifiable {
        let id: String
        let date: Date
        let kind: MarkerKind
    }

    private struct PlacedMarker: Identifiable {
        let marker: Marker
        let lineY: CGFloat
        let labelY: CGFloat

        var id: String { marker.id }
    }

    private struct PlacedPhase: Identifiable {
        let segment: DaySegment
        let labelY: CGFloat
        /// How far the label may slide from `labelY` to stay on screen, negative for up.
        let slack: ClosedRange<CGFloat>

        var id: Int { segment.id }
    }

    /// Every label is laid out twice: once as itself, and once as its bare capsule in the
    /// mask that cuts it out of the lines.
    private enum LabelStyle {
        case glass
        case cutout
    }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let markers = placedMarkers(size: size)

            // No `GlassEffectContainer`: it renders every capsule in the container's color
            // scheme, overriding the one each label takes from the sky behind it.
            ZStack {
                RulerScrim(leadingInset: safeAreaInsets.leading)
                hourRuler(size: size, avoiding: markers)
                markerLines(markers, size: size)
                labels(markers, size: size, style: .glass)
            }
            .frame(width: size.width, height: size.height)
        }
    }

    // MARK: Layers

    private func hourRuler(size: CGSize, avoiding markers: [PlacedMarker]) -> some View {
        ForEach(day.hourMarks) { mark in
            let y = y(for: mark.date, in: size)
            let isMajor = mark.hour % 2 == 0
            let showsLabel = isMajor && !markers.contains { abs($0.labelY - y) < hourLabelClearance }

            row(at: y, alignment: .leading, size: size) {
                HStack(spacing: 6) {
                    Rectangle()
                        .fill(.white.opacity(isMajor ? 0.7 : 0.4))
                        .frame(width: isMajor ? 12 : 6, height: 1)
                        .accessibilityHidden(true)

                    if showsLabel {
                        Text(day.hourText(mark.date))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.white.opacity(0.85))
                            .shadow(color: .black.opacity(0.3), radius: 1, y: 0.5)
                    }
                }
                .padding(.leading, safeAreaInsets.leading)
            }
        }
    }

    /// Lines run under the labels and break around each one, since glass shows a line through
    /// its text. A marker's label sits on its own line, a nearby marker's line can cross it,
    /// and phase labels slide across lines while scrolling.
    private func markerLines(_ markers: [PlacedMarker], size: CGSize) -> some View {
        ZStack {
            ForEach(markers.filter { drawsLine($0.marker) }) { placed in
                markerLine(for: placed.marker)
                    .position(x: size.width / 2, y: placed.lineY)
            }
        }
        .mask {
            // Padded before the cutouts, which lay out across the full width like the labels.
            Rectangle()
                .padding(.trailing, lineTrailingInset)
                .overlay {
                    labels(markers, size: size, style: .cutout)
                        .blendMode(.destinationOut)
                }
                .compositingGroup()
        }
        .accessibilityHidden(true)
    }

    /// Every label, so the lines' mask cuts out exactly what the glass pass draws.
    @ViewBuilder
    private func labels(_ markers: [PlacedMarker], size: CGSize, style: LabelStyle) -> some View {
        ForEach(markers) { placed in
            row(at: placed.labelY, alignment: .leading, size: size) {
                markerLabel(for: placed.marker, scheme: SkyGradient.labelScheme(over: skyColor(at: placed.labelY, in: size)), style: style)
                    .onGeometryChange(for: CGFloat.self) { proxy in
                        proxy.size.width
                    } action: { width in
                        if style == .glass {
                            markerLabelWidths[placed.marker.id] = width
                        }
                    }
                    .padding(.leading, safeAreaInsets.leading + horizontalPadding)
            }
        }
        // Labels are keyed by segment index, so a new phase sequence gets new
        // labels rather than morphing one phase's capsule into another's.
        phaseLabels(size: size, beside: markers, style: style)
            .id(day.phaseSequence)
    }

    /// Each capsule is tinted with its phase's color, so that color picks its scheme too. A rated
    /// label opens its session's outlook, which says why it rates as it does.
    private func phaseLabels(size: CGSize, beside markers: [PlacedMarker], style: LabelStyle) -> some View {
        ForEach(placedPhases(size: size)) { placed in
            let segment = placed.segment
            let phaseColor = segment.phase.color
            let glass = Glass.regular.tint(phaseColor.opacity(0.5))
            let scheme = SkyGradient.labelScheme(over: phaseColor)
            let session = phaseSessions[segment.interval.start]
            let spoken = [text(for: segment), session.map { OutlookLabel.spoken(rating: $0.rating, cloudCover: $0.cloudCover) }]
                .compactMap(\.self)
                .joined(separator: ", ")
            row(at: placed.labelY, alignment: .trailing, size: size) {
                Group {
                    if let session, style == .glass {
                        OutlookButton(session: session, isToday: day.contains(now)) {
                            phaseLabel(for: segment, session: session, glass: glass.interactive(), scheme: scheme, style: style)
                        }
                        .accessibilityLabel(spoken)
                    } else {
                        phaseLabel(for: segment, session: session, glass: glass, scheme: scheme, style: style)
                            // Replaces the label's tree, where an element that ignores its children
                            // still leaves VoiceOver a second copy of the text.
                            .accessibilityRepresentation {
                                Text(spoken)
                            }
                    }
                }
                .frame(maxWidth: phaseLabelWidth(for: placed, beside: markers, size: size), alignment: .trailing)
                .padding(.trailing, safeAreaInsets.trailing + horizontalPadding)
                .visualEffect { [safeAreaInsets, heldLabelInset, slack = placed.slack] content, proxy in
                    // The scroll view's bounds in the label's own space, where the label spans 0 to its height.
                    guard let visible = proxy.bounds(of: .scrollView) else {
                        return content.offset(y: 0)
                    }
                    let top = visible.minY + safeAreaInsets.top + heldLabelInset
                    let bottom = visible.maxY - safeAreaInsets.bottom - heldLabelInset - proxy.size.height
                    let onScreen = min(max(0, top), bottom)
                    return content.offset(y: min(max(onScreen, slack.lowerBound), slack.upperBound))
                }
            }
        }
    }

    // MARK: Pieces

    /// Sunrise, sunset and now draw a line across the day, and so does precipitation where it
    /// begins, since it's the weather worth lining up against the phases. Sky changes draw
    /// none, which would stripe the whole day, and neither does a spell carried over from the night before.
    private func drawsLine(_ marker: Marker) -> Bool {
        switch marker.kind {
        case .event, .now:
            true
        case .weather(let spell, _, _):
            spell.condition.isPrecipitation && spell.interval.start > day.dayStart
        }
    }

    /// The sun's and now's lines are solid, at one opacity that reads over daylight without
    /// now's outshining the sun's. Precipitation's are dashed, with short even dashes that read
    /// as a forecast beside the sun's firm lines.
    @ViewBuilder
    private func markerLine(for marker: Marker) -> some View {
        switch marker.kind {
        case .event, .now:
            Rectangle()
                .fill(.white.opacity(0.6))
                .frame(height: 1)
        case .weather:
            HorizontalRule()
                .stroke(.white.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                .frame(height: 1)
        }
    }

    @ViewBuilder
    private func markerLabel(for marker: Marker, scheme: ColorScheme, style: LabelStyle) -> some View {
        switch marker.kind {
        case .event(let title):
            label("\(title) · \(day.timeText(marker.date))", scheme: scheme, style: style)
        case .now:
            label("Now · \(day.timeText(marker.date))", scheme: scheme, style: style)
        case .weather(let spell, let range, let inDaylight):
            switch style {
            case .glass:
                WeatherButton(
                    spell: spell,
                    range: range,
                    dayStart: day.dayStart,
                    inDaylight: inDaylight,
                    scheme: scheme,
                    showsCloudCover: showsCloudCover
                )
            case .cutout:
                WeatherButton.glyph(for: spell, inDaylight: inDaylight, showsCloudCover: showsCloudCover)
                    .background(Capsule())
            }
        }
    }

    /// A phase's label in the longest form that fits beside a marker label, which at large text
    /// sizes runs out of room: with a session, its rating, cloud cover and time, then the rating
    /// and time, then the rating alone, and last the phase alone. VoiceOver reads every part,
    /// whichever form shows.
    private func phaseLabel(for segment: DaySegment, session: OutlookSession?, glass: Glass, scheme: ColorScheme, style: LabelStyle) -> some View {
        let title = segment.phase.title
        let range = day.rangeText(of: segment)
        return ViewThatFits(in: .horizontal) {
            if let session {
                let outlook = OutlookLabel.text(rating: session.rating, cloudCover: session.cloudCover)
                label(Text("\(title) · \(outlook) · \(range)"), glass: glass, scheme: scheme, style: style)
                label(Text("\(title) · \(session.rating.title) · \(range)"), glass: glass, scheme: scheme, style: style)
                label(Text("\(title) · \(session.rating.title)"), glass: glass, scheme: scheme, style: style)
            } else {
                label(Text(text(for: segment)), glass: glass, scheme: scheme, style: style)
            }
            label(Text(title), glass: glass, scheme: scheme, style: style)
        }
    }

    private func label(_ text: String, scheme: ColorScheme, style: LabelStyle) -> some View {
        label(Text(text), scheme: scheme, style: style)
    }

    /// `scheme` comes from the sky behind the label, which the system's appearance knows
    /// nothing about. White text over daylight contrasts at only 1.5:1.
    @ViewBuilder
    private func label(_ text: Text, glass: Glass = .regular, scheme: ColorScheme, style: LabelStyle) -> some View {
        let content = text
            .font(.caption2.weight(.semibold).monospacedDigit())
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
        switch style {
        case .glass:
            content
                .glassEffect(glass, in: Capsule())
                .environment(\.colorScheme, scheme)
        case .cutout:
            content.background(Capsule())
        }
    }

    /// The phase and when it runs.
    private func text(for segment: DaySegment) -> String {
        "\(segment.phase.title) · \(day.rangeText(of: segment))"
    }

    /// Lays `content` across the full width, aligned to one edge, centered on `y`.
    private func row<Content: View>(
        at y: CGFloat, alignment: Alignment, size: CGSize, @ViewBuilder content: () -> Content
    ) -> some View {
        content()
            .frame(maxWidth: .infinity, alignment: alignment)
            .position(x: size.width / 2, y: y)
    }

    // MARK: Geometry

    /// The row's width left for a phase label after the widest marker label it can
    /// land beside, anywhere its label may slide to while scrolling.
    private func phaseLabelWidth(for placed: PlacedPhase, beside markers: [PlacedMarker], size: CGSize) -> CGFloat {
        let reach = (placed.labelY + placed.slack.lowerBound - labelSpacing)...(placed.labelY + placed.slack.upperBound + labelSpacing)
        let widestMarker = markers
            .filter { reach.contains($0.labelY) }
            .compactMap { markerLabelWidths[$0.id] }
            .max()
        let row = size.width - safeAreaInsets.leading - safeAreaInsets.trailing - 2 * horizontalPadding
        guard let widestMarker else {
            return row
        }
        return max(row - widestMarker - sideBySideGap, 0)
    }

    private func y(for date: Date, in size: CGSize) -> CGFloat {
        size.height * day.fraction(of: date)
    }

    private func skyColor(at y: CGFloat, in size: CGSize) -> Color {
        SkyGradient.color(at: size.height > 0 ? y / size.height : 0, in: day)
    }

    /// Sunrise, sunset, "now" and weather in time order, with labels nudged apart when
    /// they'd overlap. Labels on lines move for each other, and weather labels without one move
    /// for them. "Now" only appears when the current time falls on this day, and a spell under
    /// way at midnight is marked there.
    private func placedMarkers(size: CGSize) -> [PlacedMarker] {
        var markers = day.events.map { Marker(id: $0.id, date: $0.date, kind: .event($0.title)) }
        if day.contains(now) {
            markers.append(Marker(id: "Now", date: now, kind: .now))
        }
        for spell in weather {
            guard let span = spell.span(within: day) else {
                continue
            }
            markers.append(Marker(
                id: "weather-\(spell.interval.start.timeIntervalSinceReferenceDate)",
                date: spell.start(on: day),
                kind: .weather(spell, range: day.rangeText(spell.interval, span: span), inDaylight: spell.startsInDaylight(on: day))
            ))
        }
        // Ties break by id, so markers at the same instant keep one order.
        markers.sort { ($0.date, $0.id) < ($1.date, $1.id) }
        let lineYs = markers.map { y(for: $0.date, in: size) }
        let labelYs = LabelSpacing.spaced(lineYs, pinned: markers.map(drawsLine), spacing: labelSpacing)

        return zip(zip(markers, lineYs), labelYs).map { pair, labelY in
            PlacedMarker(marker: pair.0, lineY: pair.1, labelY: labelY)
        }
    }

    /// A phase's label rests at the phase's midpoint, nudged apart like the markers.
    /// While the phase is partly on screen, the label may slide toward the visible
    /// part, but only within its own phase and clear of its neighbors' resting spots.
    private func placedPhases(size: CGSize) -> [PlacedPhase] {
        // Night goes unlabeled. Its band is unmistakable, midnight cuts its range
        // short, and the blue hour labels already mark where it begins and ends.
        // A night that fills the day is the exception, since nothing else would, and so
        // is one that carries the night's outlook, which nothing else on the timeline shows.
        let segments = day.segments.filter { $0.phase != .night || $0.span == .allDay || phaseSessions[$0.interval.start] != nil }
        let labelYs = LabelSpacing.spaced(segments.map { y(for: $0.midpoint, in: size) }, spacing: labelSpacing)

        return segments.indices.map { index in
            let segment = segments[index]
            let labelY = labelYs[index]
            // A phase that fills the day has no neighbors, so its label may follow the screen
            // anywhere. Any other label leaving its phase would stop at a neighbor's resting
            // spot, which can sit under a bar once the view moves on.
            let fillsDay = segment.span == .allDay
            var highest = fillsDay ? -.infinity : y(for: segment.interval.start, in: size) + labelSpacing / 2
            var lowest = fillsDay ? .infinity : y(for: segment.interval.end, in: size) - labelSpacing / 2
            if index > 0 {
                highest = max(highest, labelYs[index - 1] + labelSpacing)
            }
            if index + 1 < labelYs.count {
                lowest = min(lowest, labelYs[index + 1] - labelSpacing)
            }
            return PlacedPhase(
                segment: segment,
                labelY: labelY,
                slack: (min(highest, labelY) - labelY)...(max(lowest, labelY) - labelY)
            )
        }
    }
}

#Preview {
    DayTimelineOverlay(
        day: .mock(),
        now: .now,
        safeAreaInsets: EdgeInsets(),
        weather: WeatherSpell.mock(),
        phaseSessions: PhotoOutlook.labelSessions(on: .mock(), hours: SkyHour.mock()),
        showsCloudCover: true
    )
        .frame(height: 24 * 72)
        .background(SkyGradient(day: .mock()))
}
