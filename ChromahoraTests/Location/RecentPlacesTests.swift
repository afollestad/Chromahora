//
//  RecentPlacesTests.swift
//  ChromahoraTests
//

import Foundation
import Testing
@testable import Chromahora

@MainActor
struct RecentPlacesTests {
    private let defaults = InMemoryDefaults()
    private let kyoto = Place(latitude: 35.0, longitude: 135.8, source: .chosen(name: "Kyoto", timeZone: "Asia/Tokyo"))
    private let reykjavik = Place(latitude: 64.1, longitude: -21.9, source: .chosen(name: "Reykjavík", timeZone: "Atlantic/Reykjavik"))

    private let device = MockPlaceProvider.sanFrancisco
    private let clears = AsyncStream<[Place]>.makeStream()

    private func makeRecents() -> RecentPlaces {
        RecentPlaces(defaults: defaults) { [clears] in clears.continuation.yield($0) }
    }

    @Test func theNewestComesFirst() {
        let recents = makeRecents()

        recents.add(kyoto)
        recents.add(reykjavik)

        #expect(recents.places == [reykjavik, kyoto])
    }

    @Test func choosingARecentPlaceMovesItUp() {
        let recents = makeRecents()

        recents.add(kyoto)
        recents.add(reykjavik)
        recents.add(kyoto)

        #expect(recents.places == [kyoto, reykjavik])
    }

    /// Two places in one cell share sun times but not names, and the person picked both.
    @Test func placesInOneCellAreKeptApart() {
        let recents = makeRecents()
        let kyotoStation = Place(latitude: 35.0, longitude: 135.76, source: .chosen(name: "Kyoto Station", timeZone: "Asia/Tokyo"))

        recents.add(kyoto)
        recents.add(kyotoStation)

        #expect(recents.places == [kyotoStation, kyoto])
    }

    @Test func theOldestGoPastCapacity() {
        let recents = makeRecents()
        let places = (0...RecentPlaces.capacity).map {
            Place(latitude: Double($0), longitude: 0, source: .chosen(name: "Place \($0)", timeZone: "UTC"))
        }

        for place in places {
            recents.add(place)
        }

        #expect(recents.places == Array(places.dropFirst().reversed()))
    }

    /// The forecast cache keeps a place per record, and needs one for each recent place and the device's.
    @Test func everyRecentPlaceFitsTheForecastCache() {
        #expect(ForecastCache.capacity > RecentPlaces.capacity)
    }

    /// The device's place always leads the sheet, so it's never recent.
    @Test func onlyChosenPlacesAreKept() {
        let recents = makeRecents()

        recents.add(Place(latitude: 37.8, longitude: -122.4, source: .device))
        recents.add(Place(latitude: 34.1, longitude: -118.2, source: .timeZone("America/Los_Angeles")))

        #expect(recents.places.isEmpty)
    }

    @Test func recentPlacesOutliveARelaunch() {
        makeRecents().add(kyoto)

        #expect(makeRecents().places == [kyoto])
    }

    @Test func clearForgetsThemForGood() {
        let recents = makeRecents()
        recents.add(kyoto)

        recents.clear()

        #expect(recents.places.isEmpty)
        #expect(makeRecents().places.isEmpty)
    }

    /// What's cached for a place goes with it, but for the places each open window shows or
    /// returns to. A closed window keeps nothing.
    @Test func clearRemovesWhatsCachedForOtherPlaces() async {
        let recents = makeRecents()
        let open = makeStore()
        recents.follow(open)
        open.choose(kyoto, now: .now)
        do {
            let closed = makeStore()
            recents.follow(closed)
            closed.choose(reykjavik, now: .now)
        }

        recents.clear()

        #expect(await keptByEachClear() == [[kyoto, device]])
    }

    /// The list is empty by then, so the sheet offers no Clear for it.
    @Test func aPlaceClearedOnScreenGoesOnceLeft() async {
        let recents = makeRecents()
        let store = makeStore()
        recents.follow(store)
        store.choose(kyoto, now: .now)
        recents.clear()

        recents.finishClearing()
        store.choose(reykjavik, now: .now)
        recents.add(reykjavik)
        recents.finishClearing()
        recents.finishClearing()

        #expect(await keptByEachClear() == [[kyoto, device], [kyoto, device], [reykjavik, device]])
    }

    /// One window still shows a cleared place while another chooses one and leaves it.
    @Test func aPlaceListedSinceTheClearIsKept() async {
        let recents = makeRecents()
        let (first, second) = (makeStore(), makeStore())
        recents.follow(first)
        recents.follow(second)
        first.choose(kyoto, now: .now)
        recents.clear()
        recents.add(reykjavik)
        second.choose(reykjavik, now: .now)

        second.useCurrentLocation(now: .now)
        recents.finishClearing()

        #expect(await keptByEachClear() == [[kyoto, device], [kyoto, reykjavik, device]])
    }

    /// A request still out for a place just left can store its answer after the clear.
    @Test func aClearIsFollowedByOneMore() async {
        let recents = makeRecents()
        let store = makeStore()
        recents.follow(store)
        recents.clear()

        recents.finishClearing()
        recents.finishClearing()

        #expect(await keptByEachClear() == [[device], [device]])
    }

    @Test func theNextLaunchFinishesAClear() async {
        let recents = makeRecents()
        let store = makeStore()
        recents.follow(store)
        store.choose(kyoto, now: .now)
        recents.clear()

        for _ in 0..<2 {
            makeRecents().follow(makeStore())
        }

        #expect(await keptByEachClear() == [[kyoto, device], [device]])
    }

    /// The places whose data each clear kept, in order.
    private func keptByEachClear() async -> [Set<Place>] {
        // Queued behind the clears' own tasks.
        await Task { clears.continuation.finish() }.value
        return await clears.stream.reduce(into: []) { $0.append(Set($1)) }
    }

    private func makeStore() -> SolarDayStore {
        SolarDayStore(provider: StubSolarDayProvider(), placeProvider: StubPlaceProvider())
    }

    @Test func unreadableDataReadsAsNone() {
        defaults.set(Data("{".utf8), forKey: "recentPlaces")

        #expect(makeRecents().places.isEmpty)
    }
}
