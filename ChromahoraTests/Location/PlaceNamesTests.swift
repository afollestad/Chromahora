//
//  PlaceNamesTests.swift
//  ChromahoraTests
//

import Foundation
import Testing
@testable import Chromahora

/// Held lookups are awaited, so a regression that never makes one would hang without the time limit.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct PlaceNamesTests {
    private let search = StubPlaceSearch()
    private let defaults = InMemoryDefaults()
    private let sanFrancisco = Place(latitude: 37.8, longitude: -122.4, source: .device)

    private func makeNames() -> PlaceNames {
        PlaceNames(search: search, defaults: defaults)
    }

    /// Looks the device up, which stores or forgets its place before the app asks for its town.
    private func locate(_ update: LocationUpdate) async throws {
        let source = StubLocationSource()
        source.script = [update]
        let provider = DevicePlaceProvider(source: source, fallback: StubPlaceProvider(), defaults: defaults) { _ in }
        _ = try await provider.currentPlace(in: .gmt)
    }

    @Test func aPlaceIsLookedUpOnce() async {
        let names = makeNames()
        #expect(names.name(for: sanFrancisco) == nil)

        await names.load(sanFrancisco)
        await names.load(Place(latitude: 37.79, longitude: -122.41, source: .device))

        #expect(names.name(for: sanFrancisco) == "San Francisco")
        #expect(search.townNameRequests == [sanFrancisco])
    }

    /// The widgets read the stored town without a lookup of their own, for its cell alone.
    @Test func theStoredTownNamesOnlyItsOwnCell() async throws {
        try await locate(.fix(latitude: 37.8, longitude: -122.4))
        await makeNames().load(sanFrancisco)

        #expect(StoredPlaceName.name(for: Place(latitude: 37.79, longitude: -122.41, source: .device), in: defaults) == "San Francisco")
        #expect(StoredPlaceName.name(for: Place(latitude: 37.3, longitude: -121.9, source: .device), in: defaults) == nil)
        #expect(StoredPlaceName.name(for: Place(latitude: 37.8, longitude: -122.4, source: .timeZone("America/Los_Angeles")), in: defaults) == nil)
    }

    /// A chosen place has its own name, and the time zone names its city.
    @Test func onlyDevicePlacesAreLookedUp() async {
        let names = makeNames()
        let kyoto = Place(latitude: 35.0, longitude: 135.8, source: .chosen(name: "Kyoto", timeZone: "Asia/Tokyo"))
        let losAngeles = Place(latitude: 34.1, longitude: -118.2, source: .timeZone("America/Los_Angeles"))

        await names.load(kyoto)
        await names.load(losAngeles)

        #expect(search.townNameRequests.isEmpty)
        #expect(names.name(for: kyoto) == nil)
        #expect(names.name(for: losAngeles) == nil)
    }

    /// Offline, the lookup fails, and the next finished location lookup asks again.
    @Test func aFailureLeavesThePlaceUnnamedUntilAskedAgain() async {
        let names = makeNames()
        search.error = StubError()

        await names.load(sanFrancisco)
        #expect(names.name(for: sanFrancisco) == nil)

        search.error = nil
        await names.load(sanFrancisco)
        #expect(names.name(for: sanFrancisco) == "San Francisco")
        #expect(search.townNameRequests.count == 2)
    }

    /// A place in no town, like one out at sea, is asked about once, not after every lookup.
    @Test func aPlaceInNoTownIsntAskedAgain() async {
        let names = makeNames()
        search.townName = nil

        await names.load(sanFrancisco)
        await names.load(sanFrancisco)

        #expect(names.name(for: sanFrancisco) == nil)
        #expect(search.townNameRequests.count == 1)
    }

    /// A lookup that never answers gives up, so it can't hold later lookups for the place joined to it.
    @Test func aLookupThatNeverAnswersGivesUp() async {
        let names = PlaceNames(search: search, defaults: defaults) { _ in }
        search.holdsResponses = true

        await names.load(sanFrancisco)
        #expect(names.name(for: sanFrancisco) == nil)

        search.holdsResponses = false
        await names.load(sanFrancisco)
        #expect(names.name(for: sanFrancisco) == "San Francisco")
    }

    /// A relaunch names the last place at once, even offline.
    @Test func theLastNameOutlivesARelaunch() async throws {
        try await locate(.fix(latitude: 37.8, longitude: -122.4))
        await makeNames().load(sanFrancisco)
        search.error = StubError()

        #expect(makeNames().name(for: sanFrancisco) == "San Francisco")
        #expect(search.townNameRequests.count == 1)
    }

    /// A lookup for a place the device has left can finish after the newest one's, and mustn't
    /// replace the name the next launch shows at once.
    @Test func onlyTheNewestPlacesNameOutlivesARelaunch() async throws {
        let names = makeNames()
        let oakland = Place(latitude: 37.8, longitude: -122.2, source: .device)
        search.holdsResponses = true
        var requests = search.heldRequests.makeAsyncIterator()

        try await locate(.fix(latitude: 37.8, longitude: -122.4))
        let left = Task { await names.load(sanFrancisco) }
        let leftRequest = try #require(await requests.next())
        try await locate(.fix(latitude: 37.8, longitude: -122.2))
        let newest = Task { await names.load(oakland) }
        let newestRequest = try #require(await requests.next())
        newestRequest.answer("Oakland")
        await newest.value
        leftRequest.answer("San Francisco")
        await left.value

        search.error = StubError()
        #expect(makeNames().name(for: oakland) == "Oakland")
    }

    /// The widgets read the stored town, so going out and back home stores home's again.
    @Test func aTownAlreadyKnownIsStoredOnReturn() async throws {
        let names = makeNames()
        let oakland = Place(latitude: 37.8, longitude: -122.2, source: .device)

        try await locate(.fix(latitude: 37.8, longitude: -122.4))
        await names.load(sanFrancisco)
        search.townName = "Oakland"
        try await locate(.fix(latitude: 37.8, longitude: -122.2))
        await names.load(oakland)
        try await locate(.fix(latitude: 37.8, longitude: -122.4))
        await names.load(sanFrancisco)

        #expect(StoredPlaceName.name(for: sanFrancisco, in: defaults) == "San Francisco")
        #expect(search.townNameRequests == [sanFrancisco, oakland])
    }

    /// Turning location off forgets the stored town. A lookup still out mustn't bring it back, nor
    /// a place still on screen, as in a zone with no city to show instead.
    @Test func aTownIsntStoredAfterLocationIsTurnedOff() async throws {
        let names = makeNames()
        search.holdsResponses = true
        var requests = search.heldRequests.makeAsyncIterator()

        try await locate(.fix(latitude: 37.8, longitude: -122.4))
        let looking = Task { await names.load(sanFrancisco) }
        let request = try #require(await requests.next())
        try await locate(.denied)
        request.answer("San Francisco")
        await looking.value
        #expect(StoredPlaceName.read(from: defaults) == nil)

        await names.load(sanFrancisco)
        #expect(StoredPlaceName.read(from: defaults) == nil)
    }

    /// Each finished location lookup restarts the view's naming task, cancelling the one before.
    /// The new one joins the lookup that's out, which the cancellation mustn't throw away.
    @Test func aCancelledCallerLeavesTheLookupToTheNext() async throws {
        let names = makeNames()
        search.holdsResponses = true
        var requests = search.heldRequests.makeAsyncIterator()

        let first = Task { await names.load(sanFrancisco) }
        let request = try #require(await requests.next())
        first.cancel()
        let second = Task { await names.load(sanFrancisco) }
        // Lets the cancellation land, and the second caller arrive, while the lookup is still out.
        await Task.yield()
        request.answer("San Francisco")
        await first.value
        await second.value

        #expect(names.name(for: sanFrancisco) == "San Francisco")
        #expect(search.townNameRequests == [sanFrancisco])
    }
}
