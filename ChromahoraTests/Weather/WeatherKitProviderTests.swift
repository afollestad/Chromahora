//
//  WeatherKitProviderTests.swift
//  ChromahoraTests
//

import Foundation
import Testing
@testable import Chromahora

struct WeatherKitProviderTests {
    /// In memory, since a disk cache could still be writing once the test ends.
    private let earlier = URLCache(memoryCapacity: 1_000_000, diskCapacity: 0)

    @Test func theSharedURLCacheKeepsNoAnswers() throws {
        let url = try #require(URL(string: "https://weatherkit.apple.com/api/v2/weather/en-US/37.8/-122.4"))
        let request = URLRequest(url: url)
        let response = URLResponse(url: url, mimeType: nil, expectedContentLength: 8, textEncodingName: nil)
        URLCache.shared = earlier
        earlier.storeCachedResponse(CachedURLResponse(response: response, data: Data("forecast".utf8)), for: request)
        try #require(earlier.cachedResponse(for: request) != nil)

        _ = WeatherKitProvider()

        #expect(earlier.cachedResponse(for: request) == nil)
        #expect(URLCache.shared.diskCapacity == 0)
        #expect(URLCache.shared.memoryCapacity == 0)
    }
}
