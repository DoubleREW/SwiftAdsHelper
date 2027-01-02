import XCTest
@testable import AdsHelper

@MainActor
final class AdManagerTests: XCTestCase {
    private var requester: FakeConsentRequester!
    private var manager: AdManager!
    private var startsCount = 0

    override func setUp() async throws {
        requester = FakeConsentRequester()
        manager = AdManager()
        manager.consentRequester = requester
        startsCount = 0
        manager.startMobileAds = { [unowned self] in startsCount += 1 }
    }

    func testRequestsConsentsOnceForAllWindows() {
        manager.enable()
        manager.enable()
        waitForMainQueue()

        XCTAssertEqual(requester.completions.count, 1)
        XCTAssertFalse(manager.isEnabled)

        requester.complete(true)
        XCTAssertTrue(manager.isEnabled)

        manager.enable()
        XCTAssertEqual(requester.completions.count, 1)
        XCTAssertEqual(startsCount, 1)
    }

    func testUsesConsentsOfPreviousLaunch() {
        requester.canRequestAds = true
        manager.enable()
        waitForMainQueue()

        XCTAssertTrue(manager.isEnabled)
    }

    func testRepeatsFailedRequest() {
        manager.enable()
        requester.complete(false)
        XCTAssertFalse(manager.isEnabled)

        manager.enable()
        XCTAssertEqual(requester.completions.count, 2)
    }

    func testDisabledWhileWaitingForConsents() {
        manager.enable()
        manager.disable()
        requester.complete(true)

        XCTAssertFalse(manager.isEnabled)
    }

    func testCanBeEnabledAgain() {
        requester.canRequestAds = true
        manager.enable()
        waitForMainQueue()
        manager.disable()
        XCTAssertFalse(manager.isEnabled)

        manager.enable()
        waitForMainQueue()
        XCTAssertTrue(manager.isEnabled)
        XCTAssertEqual(startsCount, 1)
    }

    private func waitForMainQueue() {
        let expectation = expectation(description: "main queue")
        DispatchQueue.main.async { expectation.fulfill() }
        wait(for: [expectation], timeout: 1)
    }
}

@MainActor
private class FakeConsentRequester: AdConsentRequester {
    var canRequestAds = false
    var completions: [@MainActor (Bool) -> Void] = []

    func requestConsents(completion: @escaping @MainActor @Sendable (Bool) -> Void) {
        completions.append(completion)
    }

    func complete(_ isCompleted: Bool) {
        canRequestAds = isCompleted
        completions.last?(isCompleted)
    }
}
