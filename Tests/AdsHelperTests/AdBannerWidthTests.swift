import XCTest
@testable import AdsHelper

/// The banner follows the width of its column, that changes also without a transition of the window (e.g. opening
/// a sidebar or an inspector).
@MainActor
final class AdBannerWidthTests: XCTestCase {
    private var window: UIWindow!
    private var root: UIViewController!
    private var provider: MockBannerProvider!
    private var manager: AdBannerViewManager!

    override func setUp() async throws {
        provider = MockBannerProvider()
        manager = AdBannerViewManager()
        provider.delegate = manager
        manager.setup(provider: provider)

        root = UIViewController()
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 900, height: 900))
        window.rootViewController = root
        window.isHidden = false
    }

    override func tearDown() async throws {
        window.isHidden = true
        window = nil
    }

    func testFirstLoadUsesTheWidthOfTheLayout() async throws {
        _ = addBanner(width: 560)
        try await waitForLoad()

        XCTAssertEqual(provider.loadedWidths, [560])
    }

    func testLoadsAgainWhenTheWidthChanges() async throws {
        let controller = addBanner(width: 560)
        try await waitForLoad()

        resize(controller, width: 900)
        try await waitForLoad()
        resize(controller, width: 600)
        try await waitForLoad()

        XCTAssertEqual(provider.loadedWidths, [560, 900, 600])
    }

    func testLoadsOnceForAnAnimatedChange() async throws {
        let controller = addBanner(width: 560)
        try await waitForLoad()

        for width in stride(from: 600, through: 900, by: 50) {
            resize(controller, width: CGFloat(width))
        }
        try await waitForLoad()

        XCTAssertEqual(provider.loadedWidths, [560, 900])
    }

    func testDoesNotLoadAgainWithTheSameWidth() async throws {
        let controller = addBanner(width: 560)
        try await waitForLoad()

        controller.view.frame.size.height = 90
        controller.view.setNeedsLayout()
        controller.view.layoutIfNeeded()
        // Opened and closed before the request.
        resize(controller, width: 900)
        resize(controller, width: 560)
        try await waitForLoad()

        XCTAssertEqual(provider.loadedWidths, [560])
    }

    func testCentersTheOldBannerWhileWaiting() async throws {
        let controller = addBanner(width: 560)
        try await waitForLoad()

        resize(controller, width: 900)

        XCTAssertEqual(provider.bannerView?.frame.minX, 170)
    }

    func testReleasesTheBannerOfAClosedWindow() async throws {
        _ = addBanner(width: 560)
        try await waitForLoad()
        weak let banner = provider.bannerView
        XCTAssertNotNil(banner?.superview)

        manager.tearDown()
        try await waitForLoad()

        XCTAssertNil(banner)
        XCTAssertNil(manager.bannerView)
        XCTAssertFalse(manager.isBannerLoaded)
        XCTAssertEqual(provider.loadedWidths, [560])
    }

    func testForgetsTheReleasedControllers() {
        for _ in 0..<3 {
            autoreleasepool {
                let controller = AdBannerViewController(bannerViewManager: manager)
                controller.loadViewIfNeeded()
            }
        }
        let controller = AdBannerViewController(bannerViewManager: manager)
        controller.loadViewIfNeeded()

        XCTAssertEqual(Array(manager.bannerViewControllers.keys), [controller.uuid])
    }

    private func addBanner(width: CGFloat) -> AdBannerViewController {
        let controller = AdBannerViewController(bannerViewManager: manager)
        root.addChild(controller)
        controller.view.frame = CGRect(x: 0, y: 0, width: width, height: 0)
        root.view.addSubview(controller.view)
        controller.didMove(toParent: root)
        controller.becomeBannerOwner()
        controller.view.layoutIfNeeded()

        return controller
    }

    private func resize(_ controller: AdBannerViewController, width: CGFloat) {
        controller.view.frame.size.width = width
        controller.view.layoutIfNeeded()
    }

    private func waitForLoad() async throws {
        try await Task.sleep(for: AdBannerViewController.loadDelay + .milliseconds(200))
    }
}

private final class MockBannerProvider: AdBannerProvider {
    let type: AdProviderType = "mock"
    weak var delegate: (any AdBannerProviderDelegate)?
    private(set) var bannerView: UIView?
    private(set) var loadedWidths: [CGFloat] = []
    var isSetupCompleted: Bool { bannerView != nil }

    func setup(window: UIWindow) {
        bannerView = UIView()
    }

    func tearDown() {
        bannerView?.removeFromSuperview()
        bannerView = nil
    }

    func load(for size: CGSize) {
        loadedWidths.append(size.width)
        bannerView?.bounds.size = CGSize(width: size.width, height: 60)
        delegate?.adBannerProviderDidReceiveAd(self)
    }
}
