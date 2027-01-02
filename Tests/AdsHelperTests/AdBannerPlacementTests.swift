import SwiftUI
import XCTest
@testable import AdsHelper

@MainActor
final class AdBannerPlacementTests: XCTestCase {
    func testAutomaticFollowsTheTabBar() {
        let placement = AdBannerPlacement.automatic(spacing: 12)

        XCTAssertEqual(placement.resolved(isTabBarAtBottom: true), .floating(spacing: 12))
        XCTAssertEqual(placement.resolved(isTabBarAtBottom: false), .attached)
    }

    func testExplicitPlacementsIgnoreTheTabBar() {
        for isTabBarAtBottom in [true, false] {
            XCTAssertEqual(AdBannerPlacement.attached.resolved(isTabBarAtBottom: isTabBarAtBottom), .attached)
            XCTAssertEqual(
                AdBannerPlacement.floating(spacing: 4).resolved(isTabBarAtBottom: isTabBarAtBottom),
                .floating(spacing: 4))
        }
    }

    func testOnlyAttachedAvoidsTheKeyboard() {
        XCTAssertFalse(AdBannerPlacement.attached.ignoresKeyboard)
        XCTAssertTrue(AdBannerPlacement.floating().ignoresKeyboard)
        XCTAssertTrue(AdBannerPlacement.automatic().ignoresKeyboard)
    }
}
