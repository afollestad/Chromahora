//
//  SolarDayStoreReturnTests.swift
//  ChromahoraTests
//

import Foundation
import Testing
@testable import Chromahora

/// What returning to the app, which looks for the device again, does with the selected day's load.
///
/// Held requests are awaited, so a regression that never makes one would hang without the time limit.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct SolarDayStoreReturnTests {
    private let monday = Date(timeIntervalSince1970: 1_790_000_000)
    private var tuesday: Date { monday.addingTimeInterval(24 * 60 * 60) }

    private let provider = StubSolarDayProvider()
    private let places = StubPlaceProvider()

    private func makeStore() -> SolarDayStore {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return SolarDayStore(provider: provider, placeProvider: places, calendar: calendar, selectedDate: monday)
    }

    /// The retry doesn't wait for the lookup, which can take a while, and its answer doesn't start another.
    @Test func locatingLoadsAFailedDayAgainOnce() async throws {
        let store = makeStore()
        provider.error = StubError()
        await store.loadSelectedDay()
        let failedKey = store.loadKey
        places.holdsResponses = true
        var requests = places.heldRequests.makeAsyncIterator()

        let locating = Task { await store.locate() }
        let request = try #require(await requests.next())
        let retryKey = store.loadKey
        #expect(retryKey != failedKey)
        #expect(store.state.isLoading)

        await store.loadSelectedDay()
        request.answer(places.current)
        await locating.value
        #expect(store.loadKey == retryKey)
        #expect(store.state.failure is StubError)
    }

    @Test func locatingLoadsAChosenPlacesFailedDayAgain() async {
        let store = makeStore()
        store.choose(Place(latitude: 35, longitude: 135.8, source: .chosen(name: "Kyoto", timeZone: "Asia/Tokyo")), now: monday)
        provider.error = StubError()
        await store.loadSelectedDay()
        let failedKey = store.loadKey

        await store.locate()

        #expect(store.loadKey != failedKey)
        #expect(store.state.isLoading)
    }

    /// The failure can land on either side of the lookup the return starts.
    @Test(arguments: [true, false])
    func aLoadCutOffByLeavingIsTriedAgainOnce(failingBeforeTheLookup failsFirst: Bool) async throws {
        let store = makeStore()
        provider.holdsResponses = true
        var requests = provider.heldRequests.makeAsyncIterator()
        let load = Task { await store.loadSelectedDay() }
        let request = try #require(await requests.next())
        let key = store.loadKey

        store.leave()
        if failsFirst {
            request.fail(with: StubError())
            await load.value
            #expect(store.loadKey == key)
            #expect(store.state.failure is StubError)
        }
        await store.locate()
        if !failsFirst {
            request.fail(with: StubError())
            await load.value
        }
        let retryKey = store.loadKey
        #expect(retryKey != key)
        #expect(store.state.isLoading)

        let retry = Task { await store.loadSelectedDay() }
        try #require(await requests.next()).fail(with: StubError())
        await retry.value
        #expect(store.loadKey == retryKey)
        #expect(store.state.failure is StubError)
    }

    /// As when coming back the next morning, where the new day's load can share the request the
    /// night cut off.
    @Test func aDayChangedOnReturnIsTriedAgainToo() async throws {
        let store = makeStore()
        provider.holdsResponses = true
        var requests = provider.heldRequests.makeAsyncIterator()
        let night = Task { await store.loadSelectedDay() }
        let nightRequest = try #require(await requests.next())

        store.leave()
        await store.locate()
        store.selectedDate = tuesday
        night.cancel()
        let key = store.loadKey
        let morning = Task { await store.loadSelectedDay() }
        let morningRequest = try #require(await requests.next())
        nightRequest.fail(with: StubError())
        await night.value
        morningRequest.fail(with: StubError())
        await morning.value

        #expect(store.loadKey != key)
        #expect(store.state.isLoading)
    }

    @Test func aLoadBegunWhileAwayIsTriedAgain() async throws {
        let store = makeStore()
        await store.loadSelectedDay()
        provider.holdsResponses = true
        var requests = provider.heldRequests.makeAsyncIterator()

        store.leave()
        store.selectedDate = tuesday
        let key = store.loadKey
        let load = Task { await store.loadSelectedDay() }
        let request = try #require(await requests.next())
        await store.locate()
        request.fail(with: StubError())
        await load.value

        #expect(store.loadKey != key)
        #expect(store.state.isLoading)
    }

    /// As on a launch with no network, where the lookup and the load begin together.
    @Test func aLoadThatFailsOnScreenIsntTriedAgain() async throws {
        let store = makeStore()
        provider.holdsResponses = true
        var requests = provider.heldRequests.makeAsyncIterator()
        let load = Task { await store.loadSelectedDay() }
        let request = try #require(await requests.next())
        let key = store.loadKey

        await store.locate()
        request.fail(with: StubError())
        await load.value

        #expect(store.loadKey == key)
        #expect(store.state.failure is StubError)
    }

    @Test func aLoadBegunAfterReturningIsntTriedAgain() async {
        let store = makeStore()
        await store.loadSelectedDay()
        store.leave()
        await store.locate()
        store.selectedDate = tuesday
        let key = store.loadKey
        provider.error = StubError()

        await store.loadSelectedDay()

        #expect(store.loadKey == key)
        #expect(store.state.failure is StubError)
    }

    @Test func aLoadThatOutlastsLeavingDoesntCountAgainstTheNext() async throws {
        let store = makeStore()
        provider.holdsResponses = true
        var requests = provider.heldRequests.makeAsyncIterator()
        let load = Task { await store.loadSelectedDay() }
        let request = try #require(await requests.next())
        store.leave()
        await store.locate()
        request.answer()
        await load.value
        #expect(store.state.loadedDay != nil)
        store.selectedDate = tuesday
        let key = store.loadKey
        provider.error = StubError()

        await store.loadSelectedDay()

        #expect(store.loadKey == key)
        #expect(store.state.failure is StubError)
    }

    @Test func locatingLeavesALoadedDay() async {
        let store = makeStore()
        await store.loadSelectedDay()
        let key = store.loadKey

        await store.locate()

        #expect(store.loadKey == key)
        #expect(store.state.loadedDay != nil)
    }
}
