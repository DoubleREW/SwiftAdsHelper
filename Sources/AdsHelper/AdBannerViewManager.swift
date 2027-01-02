//
//  AdBannerViewManager.swift
//  DataAssistant
//
//  Created by Fausto Ristagno on 13/01/24.
//

import UIKit

fileprivate protocol AdBannerViewManagerDelegate: NSObject {
    func bannerViewManager(_ manager: AdBannerViewManager, didRemove viewController: AdBannerViewController)
}

@Observable
class AdBannerViewManager: NSObject {
    private var provider: (any AdBannerProvider)? = nil
    @ObservationIgnored
    private var sceneObserver: SceneDisconnectObserver?

    fileprivate weak var delegate: AdBannerViewManagerDelegate? = nil
    private(set) var isBannerLoaded: Bool = false
    /// The width of the last banner requested.
    private(set) var requestedWidth: CGFloat? = nil
    fileprivate var bannerViewControllers = [UUID: WeakAdBannerViewController]()
    private var bannerViewControllersPath: [UUID] = []
    private var activeBannerViewControllerUUID: UUID? {
        return bannerViewControllersPath.last
    }
    private var activeBannerViewController: AdBannerViewController? {
        guard let uuid = activeBannerViewControllerUUID else {
            return nil
        }

        return bannerViewControllers[uuid]?.ref
    }
    var bannerView: UIView? {
        get {
            provider?.bannerView
        }
    }
    var isSetupCompleted: Bool {
        provider?.isSetupCompleted == true
    }

    struct Notification {
        static let bannerViewActionWillBegin = NSNotification.Name(rawValue: "bannerViewActionWillBegin")
        static let bannerViewActionDidFinish = NSNotification.Name(rawValue: "bannerViewActionDidFinish")
    }

    fileprivate struct WeakAdBannerViewController: Equatable, Hashable {
        weak var ref: AdBannerViewController?

        init (ref: AdBannerViewController) {
            self.ref = ref
        }

        static func == (lhs: WeakAdBannerViewController, rhs: WeakAdBannerViewController) -> Bool {
            return lhs.ref === rhs.ref
        }

        func hash(into hasher: inout Hasher) {
            hasher.combine(ref)
        }
    }

    func loadBannerAd(in view: UIView, width: CGFloat) {
        if let controller = findBannerViewController(of: view) {
            bannerViewControllersPath.removeAll { $0 == controller.uuid }
            bannerViewControllersPath.append(controller.uuid)
        }

        requestedWidth = width
        provider?.load(for: CGSize(width: width, height: view.bounds.height))
    }

    internal func setup(provider: (any AdBannerProvider)? = nil) {
        guard self.provider?.isSetupCompleted != true || self.provider?.type != provider?.type else {
            return
        }
        
        self.provider = provider
    }

    internal func setup(window: UIWindow) {
        provider?.setup(window: window)

        if let scene = window.windowScene {
            sceneObserver = SceneDisconnectObserver(scene: scene) { [weak self, weak window] in
                self?.tearDown()
                // Something in the web view of the ad keeps the closed window alive, even if the banner has already been
                // released: without this, all the content of the window would stay in memory with it.
                window?.rootViewController = nil
            }
        }
    }

    /// Releases the banner of a closed window.
    internal func tearDown() {
        provider?.tearDown()
        provider = nil
        isBannerLoaded = false
        requestedWidth = nil
    }

    internal func add(bannerViewController controller: AdBannerViewController) {
        self.bannerViewControllers[controller.uuid] = WeakAdBannerViewController(ref: controller)
    }

    internal func remove(bannerViewController controller: AdBannerViewController) {
        self.bannerViewControllers.removeValue(forKey: controller.uuid)
        self.delegate?.bannerViewManager(self, didRemove: controller)
    }

    internal func bannerViewController(didDisappear controller: AdBannerViewController) {
        self.bannerViewControllersPath.removeAll { $0 == controller.uuid }
        if let activeBannerViewControllerUUID {
            self.bannerViewControllers[activeBannerViewControllerUUID]?.ref?.becomeBannerOwner()
        }
    }

    private func refreshBannerViewControllers() {
        for controller in bannerViewControllers.values {
            controller.ref?.updateLayout()
        }
    }

    private func findBannerViewController(of view: UIView) -> AdBannerViewController? {
        var responder = view.next;
        while (responder != nil) {
            if let viewController = responder as? AdBannerViewController {
                return viewController
            }
                
            responder = responder?.next
        }

        return nil
    }

    private func postBannerViewActionWillBeginNotification() {
        NotificationCenter.default.post(name: Notification.bannerViewActionWillBegin, object: self)
    }

    private func postBannerViewActionDidFinishNotification() {
        NotificationCenter.default.post(name: Notification.bannerViewActionDidFinish, object: self)
    }
}

extension AdBannerViewManager: AdBannerProviderDelegate {
    func adBannerProviderDidReceiveAd(_ provider: AdBannerProvider) {
        isBannerLoaded = true
        refreshBannerViewControllers()
    }

    func adBannerProvider(_ provider: AdBannerProvider, didFailToReceiveAdWithError error: Error) {
        isBannerLoaded = false
    }

    func adBannerProviderWillPresentScreen(_ provider: AdBannerProvider) {
        postBannerViewActionWillBeginNotification()
    }

    func adBannerProviderDidDismissScreen(_ provider: AdBannerProvider) {
        postBannerViewActionDidFinishNotification()
    }
}
