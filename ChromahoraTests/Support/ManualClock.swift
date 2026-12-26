//
//  ManualClock.swift
//  ChromahoraTests
//

import Foundation

/// A time that moves only when a test moves it.
@MainActor
final class ManualClock {
    var now: Date

    init(_ now: Date) {
        self.now = now
    }
}
