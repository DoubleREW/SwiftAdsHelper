//
//  AdBannerViewController.swift
//  DataAssistant
//
//  Created by Fausto Ristagno on 13/01/24.
//

import Foundation
import GoogleMobileAds

protocol AdBannerViewControllerDelegate: AnyObject {
    func adBannerViewControllerSizeDidChange(size: CGSize)
    func adBannerViewControllerStateDidChange(loaded: Bool)
}

class AdBannerViewController: UIViewController {
    let uuid = UUID()
    private let bannerViewManager: AdBannerViewManager
    weak var delegate: AdBannerViewControllerDelegate? = nil

    static let loadDelay: Duration = .milliseconds(300)
    private var scheduledLoad: Task<Void, Never>?

    init(bannerViewManager: AdBannerViewManager) {
        self.bannerViewManager = bannerViewManager

        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        scheduledLoad?.cancel()
        bannerViewManager.remove(bannerViewController: self)
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        // Until the banner of the new width arrives, the old one can be wider than the view.
        view.clipsToBounds = true

        bannerViewManager.add(bannerViewController: self)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)

        becomeBannerOwner()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)

        becomeBannerOwner()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)

        bannerViewManager.bannerViewController(didDisappear: self)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()

        if let bannerView = bannerViewManager.bannerView, bannerView.superview === view {
            bannerView.frame.origin = CGPoint(x: (view.bounds.width - bannerView.bounds.width) / 2, y: 0)
        }

        // `viewWillTransition(to:with:)` isn't called when only the column that contains the banner changes, e.g.
        // opening a sidebar or an inspector: the layout is the only place that sees every change of width.
        if needsBannerOfAnotherWidth {
            scheduleBannerLoad()
        }
    }

    /// The width available to the banner.
    var availableWidth: CGFloat {
        view.bounds.inset(by: view.safeAreaInsets).width
    }

    /// Whether this controller shows the banner, or no controller does because it isn't loaded yet.
    private var canLoadBanner: Bool {
        guard isViewLoaded, view.window != nil, availableWidth > 0 else { return false }

        return !bannerViewManager.isBannerLoaded || bannerViewManager.bannerView?.superview === view
    }

    private var needsBannerOfAnotherWidth: Bool {
        guard canLoadBanner else { return false }
        guard let requestedWidth = bannerViewManager.requestedWidth else { return true }

        return abs(requestedWidth - availableWidth) >= 1
    }

    /// Loads the banner once the width is stable: one request at the end of an animation or of a window resize,
    /// not one for every step.
    private func scheduleBannerLoad() {
        scheduledLoad?.cancel()
        scheduledLoad = Task { [weak self] in
            try? await Task.sleep(for: Self.loadDelay)

            guard !Task.isCancelled, let self, self.canLoadBanner else { return }
            guard !self.bannerViewManager.isBannerLoaded || self.needsBannerOfAnotherWidth else { return }

            self.bannerViewManager.loadBannerAd(in: self.view, width: self.availableWidth)
        }
    }

    func becomeBannerOwner() {
        if !bannerViewManager.isSetupCompleted {
            guard isViewLoaded else { return }
            guard let window = view.window else { return }

            bannerViewManager.setup(window: window)
        }

        if !bannerViewManager.isBannerLoaded {
            scheduleBannerLoad()
        } else if let bannerView = bannerViewManager.bannerView, bannerView.superview != view {
            view.addSubview(bannerView)
            // The previous owner may have had another width.
            view.setNeedsLayout()
        }

        delegate?.adBannerViewControllerStateDidChange(loaded: bannerViewManager.isBannerLoaded)

        if let bannerView = bannerViewManager.bannerView {
            delegate?.adBannerViewControllerSizeDidChange(size: bannerView.bounds.size)
        }
    }

    func updateLayout() {
        // The banner view is shared by every banner controller: only one on screen takes it. Controllers off
        // screen (e.g. those of the other tabs) just update their state, otherwise the last one refreshed
        // would take the banner away from the visible one, leaving an empty space there.
        if isViewLoaded && view.window != nil {
            becomeBannerOwner()
        } else {
            delegate?.adBannerViewControllerStateDidChange(loaded: bannerViewManager.isBannerLoaded)
        }

        UIView.animate(withDuration: 0.25) {
            self.view.setNeedsLayout()
            self.view.layoutIfNeeded()
        }
    }
}
