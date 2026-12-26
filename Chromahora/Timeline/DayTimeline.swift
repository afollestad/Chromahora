//
//  DayTimeline.swift
//  Chromahora
//

import SwiftUI

/// A scrolling, top-to-bottom view of one day. `pointsPerHour` sets the zoom
/// level. The view opens centered on the current time when showing today, and
/// on the middle of its brightest phase otherwise, unless `DayPager` opens it at an end.
struct DayTimeline: View {
    let day: SolarDay
    let now: Date
    /// The forecast's spells, which the overlay marks where they fall on this day.
    var weather: [WeatherSpell] = []
    /// The forecast's hours, which the cloud band and the golden hours' ratings read.
    var hours: [SkyHour] = []
    /// The sky behind the title, which `DayScreen` tints the title and picks the bar's scheme with.
    @Binding var skyBehindTitle: Color
    /// The title's center in global coordinates, which places that sky sample.
    var titleMidY: CGFloat = 0
    /// Whether the sources button `DayPager` floats over the timeline takes the dark scheme.
    /// Like the bar, it stays put while the sky scrolls under it, so it takes the bar's
    /// hysteresis rather than a label's scheme.
    @Binding var isSourcesDark: Bool
    /// The sources button's center in global coordinates, which places the sky sample behind it.
    var sourcesMidY: CGFloat = 0
    /// Scrolls whenever it changes: to the focus time for Today, or to a phase or spell the
    /// day panel asks for.
    var focus = TimelineFocus()
    /// The day panel's footprint on the trailing edge, zero without one. Labels clear it, and
    /// lines and the sources button stop short of it, since its glass would show a line through
    /// its text. It isn't safe area, which would reach the lines only mixed with the device's.
    var panelInset: CGFloat = 0
    /// The screen's safe area, sources bar included. The timeline draws edge to edge, so its
    /// content sees no insets, and `DayPager` measures them where a push doesn't move them.
    var safeAreaInsets = EdgeInsets()
    /// The timeline's top edge in global coordinates, which places the sky samples behind the
    /// title and the sources button.
    var timelineMinY: CGFloat = 0
    /// Where the view opens.
    var opening = Opening.focus
    /// Whether this is the page on screen rather than one `DayPager` is pushing off it. Only
    /// the page on screen reports the skies under the chrome, follows `focus` and pages.
    var isCurrent = true
    /// Called when a drag that began at one of the ends lets go past it, beyond `EdgePull.threshold`.
    var onPullThrough: ((VerticalEdge) -> Void)?
    /// Where the scroll puts the day's top edge on screen, for the copy of the sky `DayPager`
    /// keeps behind the pages, which overscrolling uncovers. The timeline paints none of its own,
    /// which would be a second copy to move on every frame of a scroll. Only the page on screen
    /// writes it.
    @Binding var pagerSkyTop: CGFloat
    var pointsPerHour = Self.defaultPointsPerHour

    /// The zoom a timeline opens at, which `DayPager`'s copy of the sky is drawn at too.
    static let defaultPointsPerHour: CGFloat = 72

    private let focusAnchorID = "focus"
    private let requestAnchorID = "request"

    /// Room past the bars at each end of the day, so a label centered on a line near
    /// midnight scrolls clear of them: half the tallest label, at the accessibility1
    /// cap, plus the gap held labels keep from the bars.
    private static let edgeClearance: CGFloat = 24

    /// The bar turns dark below this range and light above it, so scrolling slowly
    /// across the crossover doesn't flicker the title.
    private static let darkBarLuminance = (SkyGradient.crossoverLuminance - 0.01)...(SkyGradient.crossoverLuminance + 0.01)

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// How far the timeline is pulled past the end it can page through, if it is. Only
    /// `EdgePullHint` reads it, so a pull redraws the hint rather than the whole timeline.
    @State private var edgePull: EdgePull?
    /// The end the current drag began at, the only one it can page through, until it lets go
    /// short of it or the day changes. A drag that scrolls into an end, like a fling, meets the
    /// rubber band without a hint or a page.
    @State private var pageableEdge: VerticalEdge?

    var body: some View {
        // Worked out once here, not on each frame the sky behind the title and the sources button is sampled.
        let skyStops = SkyGradient.stops(for: day)
        // Here rather than in the overlay, which lays out every label twice, for the glass and its cutout.
        let phaseSessions = PhotoOutlook.labelSessions(on: day, hours: hours)
        let focusOffset = contentHeight * day.fraction(of: day.focusDate(now: now))
        ScrollViewReader { proxy in
            ScrollView {
                ZStack {
                    // Days with the same phase sequence glide between each other's stops.
                    // Others can't pair up their stops, so they crossfade.
                    SkyGradient(day: day)
                        .id(day.phaseSequence)
                        .transition(.opacity)
                    // Under the overlay's scrim, which keeps the ruler legible over it. Kept to the
                    // day, since the padding past its ends shows `DayPager`'s copy carrying the band
                    // on, which a second translucent band would double.
                    CloudBand(day: day, hours: hours, leadingInset: labelInsets.leading)
                        .clipped()
                    DayTimelineOverlay(
                        day: day,
                        now: now,
                        safeAreaInsets: labelInsets,
                        weather: weather,
                        phaseSessions: phaseSessions,
                        showsCloudCover: hours.contains { $0.falls(on: day) },
                        lineTrailingInset: panelInset > 0 ? labelInsets.trailing : 0
                    )
                        // Past accessibility1, even a shortened phase label wraps beside a marker
                        // on a 390pt-wide phone. Applied out here so the overlay's scaled
                        // spacing stops growing at the same size.
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                }
                .animation(reduceMotion ? nil : .smooth, value: day)
                .frame(height: contentHeight)
                .overlay(alignment: .top) {
                    // Invisible scroll target. The padding keeps its one-point
                    // frame at the focus time.
                    Color.clear
                        .frame(height: 1)
                        .id(focusAnchorID)
                        .padding(.top, focusOffset)
                }
                .overlay(alignment: .top) {
                    // The same for the time the day panel last asked for.
                    Color.clear
                        .frame(height: 1)
                        .id(requestAnchorID)
                        .padding(.top, contentHeight * day.fraction(of: requestedDate))
                }
                // Without this the day ends flush with the screen, under the bars, where a scroll
                // view can't reach past it. Padding rather than content margins, so centering on
                // the focus still uses the whole screen, and the sky continued in the
                // background fills it, so time stays proportional.
                .padding(.top, topClearance)
                .padding(.bottom, bottomClearance)
            }
            // The day before opens at its end from its first layout. Scrolling there once it appears
            // would move its sky copy mid-push, outside the push's animation, and leave the copy
            // standing where the push ends.
            .defaultScrollAnchor(opening == .end ? .bottom : nil, for: .initialOffset)
            .overlay {
                EdgePullHint(pull: $edgePull, day: day, insets: labelInsets, clearance: Self.edgeClearance)
            }
            .ignoresSafeArea()
            // Blurs labels and lines under the bars when the timeline stands alone. `DayPager` sets
            // the same on the scroll view the bars take their effect from.
            .scrollEdgeEffectStyle(.soft, for: .vertical)
            // A page pulled in from another day lays out at the end it opens at.
            .onAppear {
                if opening == .focus {
                    proxy.scrollTo(focusAnchorID, anchor: .center)
                }
            }
            // Only a new day moves the focus. The same day with new times, as after a
            // relocation, keeps the scroll where the reader left it.
            .onChange(of: day.dayStart) {
                // A drag still held would page past the day that just arrived, and a still finger
                // sends no geometry change to clear the hint.
                pageableEdge = nil
                edgePull = nil
                withAnimation(reduceMotion ? nil : .default) {
                    proxy.scrollTo(focusAnchorID, anchor: .center)
                }
            }
            // A scroll view keeps its top in place as its height changes, so turning the phone would
            // leave Now off the bottom, and `defaultScrollAnchor` for `.sizeChanges` does nothing here.
            // Another day's top may be the midnight it was pulled in from.
            .onScrollGeometryChange(for: Viewport.self) { geometry in
                Viewport(height: geometry.containerSize.height, focusY: topClearance + focusOffset - geometry.visibleRect.minY)
            } action: { old, new in
                if day.contains(now), old.height != new.height, let anchor = anchorKeepingFocus(from: old, to: new) {
                    proxy.scrollTo(focusAnchorID, anchor: anchor)
                }
            }
            // Today on another day scrolls once that day loads, through the change above.
            .onChange(of: focus) {
                guard isCurrent, day.contains(focus.date ?? now) else {
                    return
                }
                withAnimation(reduceMotion ? nil : .default) {
                    proxy.scrollTo(focus.date == nil ? focusAnchorID : requestAnchorID, anchor: .center)
                }
            }
            .onScrollGeometryChange(for: Color.self) { geometry in
                sky(atGlobalY: titleMidY, in: geometry, stops: skyStops)
            } action: { _, color in
                if isCurrent {
                    skyBehindTitle = color
                }
            }
            .onScrollGeometryChange(for: Color.self) { geometry in
                sky(atGlobalY: sourcesMidY, in: geometry, stops: skyStops)
            } action: { _, color in
                if isCurrent {
                    updateSourcesScheme(over: color)
                }
            }
            .onScrollGeometryChange(for: EdgePull?.self) { geometry in
                EdgePull(geometry)
            } action: { _, pull in
                edgePull = pull?.edge == pageableEdge ? pull : nil
            }
            // Only a drag that began at an end and lets go past the threshold pages through it.
            .onScrollPhaseChange { oldPhase, newPhase, context in
                if newPhase == .interacting, oldPhase != .interacting {
                    pageableEdge = [VerticalEdge.top, .bottom].first { EdgePull.isAt($0, in: context.geometry) }
                    return
                }
                guard oldPhase == .interacting else {
                    return
                }
                // Let go short of the end it began at, so momentum carrying back into it only bounces.
                guard let pull = EdgePull(context.geometry), pull.edge == pageableEdge else {
                    pageableEdge = nil
                    return
                }
                if isCurrent, pull.isArmed {
                    onPullThrough?(pull.edge)
                }
            }
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                topClearance - geometry.visibleRect.minY
            } action: { _, top in
                // Unanimated, so the copy can't trail the content through an animated scroll.
                if isCurrent {
                    withTransaction(\.disablesAnimations, true) {
                        pagerSkyTop = top
                    }
                }
            }
        }
    }

    /// The insets labels keep from each edge: the device's, and the day panel's on the trailing one.
    private var labelInsets: EdgeInsets {
        var insets = safeAreaInsets
        insets.trailing += panelInset
        return insets
    }

    private var contentHeight: CGFloat {
        Self.contentHeight(of: day, pointsPerHour: pointsPerHour)
    }

    /// How tall `day` draws, which time is proportional to.
    static func contentHeight(of day: SolarDay, pointsPerHour: CGFloat = defaultPointsPerHour) -> CGFloat {
        pointsPerHour * day.duration / (60 * 60)
    }

    /// Where the day starts in the scroll content, below the padding that lets midnight clear the bar.
    private var topClearance: CGFloat {
        safeAreaInsets.top + Self.edgeClearance
    }

    private var bottomClearance: CGFloat {
        safeAreaInsets.bottom + Self.edgeClearance
    }

    /// Where to scroll the focus to so it stays as far down the screen, clear of the bars, or nil if it wasn't showing.
    private func anchorKeepingFocus(from old: Viewport, to new: Viewport) -> UnitPoint? {
        // By the old screen alone, since the bars' insets may already be the new one's.
        guard old.height > 0, 0...old.height ~= old.focusY else {
            return nil
        }
        let y = min(old.focusY * new.height / old.height, new.height - bottomClearance)
        // Less the scroll target's one point, which `scrollTo` lines up by the same anchor. Left in,
        // the focus would creep up with each step of an iPad window's resize.
        return UnitPoint(x: 0.5, y: max(y, topClearance) / (new.height - 1))
    }

    /// The sky scrolled to a point on screen, such as behind the title or the sources button,
    /// from the day's gradient `stops`.
    private func sky(atGlobalY globalY: CGFloat, in geometry: ScrollGeometry, stops: [Gradient.Stop]) -> Color {
        let y = geometry.visibleRect.minY + globalY - timelineMinY - topClearance
        return SkyGradient.color(at: y / contentHeight, in: stops)
    }

    /// Assigned only when it flips, so scrolling doesn't redraw the pager every frame.
    private func updateSourcesScheme(over color: Color) {
        let isDark = Self.prefersDarkBar(over: color, wasDark: isSourcesDark)
        if isDark != isSourcesDark {
            isSourcesDark = isDark
        }
    }

    /// Whether the bar should be dark over `color`. Inside `darkBarLuminance` it keeps `wasDark`.
    static func prefersDarkBar(over color: Color, wasDark: Bool) -> Bool {
        let luminance = SkyGradient.luminance(of: color)
        if luminance < darkBarLuminance.lowerBound {
            return true
        }
        if luminance > darkBarLuminance.upperBound {
            return false
        }
        return wasDark
    }

    /// The time the day panel last asked for, or the focus time once the day no longer holds it.
    private var requestedDate: Date {
        focus.date.flatMap { day.contains($0) ? $0 : nil } ?? day.focusDate(now: now)
    }
}

extension DayTimeline {
    /// The timeline's height on screen, and its focus's distance from the top of it.
    private struct Viewport: Equatable {
        let height: CGFloat
        let focusY: CGFloat
    }

    /// Where the view opens: on its focus, or for a page pulled in from the day before or
    /// after, at the end that meets the day it left.
    enum Opening {
        case focus
        case start
        case end
    }
}

#Preview {
    @Previewable @State var sky = DayPhase.night.color
    @Previewable @State var isSourcesDark = true
    @Previewable @State var skyTop: CGFloat = 0
    let day = SolarDay.mock()
    // An iPhone's status bar and home indicator, which `DayPager` would measure.
    DayTimeline(
        day: day,
        now: .now,
        weather: WeatherSpell.mock(),
        hours: SkyHour.mock(),
        skyBehindTitle: $sky,
        isSourcesDark: $isSourcesDark,
        safeAreaInsets: EdgeInsets(top: 62, leading: 0, bottom: 34, trailing: 0),
        pagerSkyTop: $skyTop
    )
    // The copy of the sky `DayPager` keeps behind its pages.
    .background {
        ZStack {
            DaySky(day: day, height: DayTimeline.contentHeight(of: day), top: $skyTop)
            RulerScrim(leadingInset: 0)
        }
        .ignoresSafeArea()
    }
}
