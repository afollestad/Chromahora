//
//  EarlierStorageTests.swift
//  ChromahoraTests
//

import Foundation
import Testing
@testable import Chromahora

@MainActor
struct EarlierStorageTests {
    private let temporary = TemporaryDirectory("EarlierStorageTests")
    private let defaults = InMemoryDefaults()

    private var month: URL {
        temporary.url.appending(path: "SolarDays/v1_2026-09_419_-877_America-Chicago.json")
    }

    private var forecast: URL {
        temporary.url.appending(path: "Forecast.json")
    }

    private var other: URL {
        temporary.url.appending(path: "Other.json")
    }

    init() throws {
        try FileManager.default.createDirectory(at: month.deletingLastPathComponent(), withIntermediateDirectories: true)
        for file in [month, forecast, other] {
            try Data("{}".utf8).write(to: file)
        }
        for key in ["lastDevicePlace", "lastDevicePlaceName", "recentPlaces"] {
            defaults.set(Data("{}".utf8), forKey: key)
        }
    }

    @Test func onlyWhatMovedToTheAppGroupIsDeleted() {
        EarlierStorage.delete(from: defaults, caches: temporary.url)

        #expect(!exists(month.deletingLastPathComponent()))
        #expect(!exists(forecast))
        #expect(exists(other))
        #expect(defaults.object(forKey: "lastDevicePlace") == nil)
        #expect(defaults.object(forKey: "lastDevicePlaceName") == nil)
        #expect(defaults.object(forKey: "recentPlaces") != nil)
    }

    @Test func cachesStillInUseWithoutTheAppGroupStay() {
        EarlierStorage.delete(from: defaults, caches: temporary.url, sharedCaches: temporary.url)

        #expect(exists(month))
        #expect(exists(forecast))
    }

    private func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path(percentEncoded: false))
    }
}
