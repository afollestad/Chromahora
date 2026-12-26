//
//  MoonGlyphTests.swift
//  ChromahoraTests
//

import Testing
@testable import Chromahora

struct MoonGlyphTests {
    @Test(arguments: [MoonPhase.waxingCrescent, .firstQuarter, .waxingGibbous])
    func aWaxingMoonIsLitOnTheRightOnlyInTheNorth(phase: MoonPhase) {
        #expect(phase.isLitOnRight(fromSouth: false))
        #expect(!phase.isLitOnRight(fromSouth: true))
    }

    @Test(arguments: [MoonPhase.waningGibbous, .lastQuarter, .waningCrescent])
    func aWaningMoonIsLitOnTheLeftOnlyInTheNorth(phase: MoonPhase) {
        #expect(!phase.isLitOnRight(fromSouth: false))
        #expect(phase.isLitOnRight(fromSouth: true))
    }
}
