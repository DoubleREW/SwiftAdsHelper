//
//  AdmobAdProvider.swift
//
//
//  Created by Fausto Ristagno on 22/01/24.
//

import UIKit
import GoogleMobileAds

extension AdProviderType {
    public static let admobBanner: Self = "admobBanner"
    public static let admobInterstitial: Self = "admobInterstitial"
}

public class AdmobAdBannerProvider : NSObject, AdBannerProvider {
    public var type: AdProviderType {
        .admobBanner
    }

    public private(set) var admobUnitId: String

    public weak var delegate: AdBannerProviderDelegate? = nil

    private var admobBannerView: GADBannerView? = nil

    public var bannerView: UIView? {
        admobBannerView
    }

    public var isSetupCompleted: Bool {
        admobBannerView?.rootViewController != nil
    }

    public init(admobUnitId: String) {
        self.admobUnitId = admobUnitId
    }

    public func setup(window: UIWindow) {
        guard admobBannerView == nil || admobBannerView!.rootViewController != window.rootViewController else {
            return
        }
        
        admobBannerView = GADBannerView()
        admobBannerView!.adUnitID = admobUnitId
        admobBannerView!.delegate = self
        admobBannerView!.backgroundColor = .clear
        admobBannerView!.rootViewController = window.rootViewController

        #if DEBUG
        print("Google Mobile Ads SDK version: \(GADMobileAds.sharedInstance().versionNumber)");
        #endif
    }
    
    public func load(for size: CGSize) {
        guard let admobBannerView else {
            return
        }

        admobBannerView.adSize = GADCurrentOrientationAnchoredAdaptiveBannerAdSizeWithWidth(size.width)

        let request = GADRequest()
        request.scene = admobBannerView.rootViewController?.view.window?.windowScene

        admobBannerView.load(request)
    }

    public func tearDown() {
        admobBannerView?.removeFromSuperview()
        admobBannerView?.delegate = nil
        admobBannerView?.rootViewController = nil
        admobBannerView = nil
    }
}

extension AdmobAdBannerProvider: GADBannerViewDelegate {
    public func bannerViewDidReceiveAd(_ bannerView: GADBannerView) {
        delegate?.adBannerProviderDidReceiveAd(self)
    }

    public func bannerView(_ bannerView: GADBannerView, didFailToReceiveAdWithError error: Error) {
        delegate?.adBannerProvider(self, didFailToReceiveAdWithError: error)
    }

    public func bannerViewWillPresentScreen(_ bannerView: GADBannerView) {
        delegate?.adBannerProviderWillPresentScreen(self)
    }

    public func bannerViewDidDismissScreen(_ bannerView: GADBannerView) {
        delegate?.adBannerProviderDidDismissScreen(self)
    }
}

public class AdmobAdInterstitialProvider : NSObject, AdFullscreenProvider {
    public var type: AdProviderType {
        .admobInterstitial
    }

    public private(set) var admobUnitId: String
    public weak var delegate: AdFullscreenProviderDelegate? = nil
    private weak var rootViewController: UIViewController? = nil
    private var interstitial: GADInterstitialAd?

    public init(admobUnitId: String) {
        self.admobUnitId = admobUnitId
    }

    public var isSetupCompleted: Bool {
        rootViewController != nil
    }

    public var isReady: Bool {
        interstitial != nil
    }

    public var isLoadingAd: Bool = false

    public func setup(rootViewController: UIViewController) {
        self.rootViewController = rootViewController
    }
    
    public func load() {
        guard !isLoadingAd else { return }

        isLoadingAd.toggle()

        let request = GADRequest()
        request.scene = rootViewController?.view.window?.windowScene

        // Google doesn't say on which thread it calls back: a `@Sendable` closure doesn't assume the main one.
        GADInterstitialAd.load(withAdUnitID: admobUnitId, request: request) { @Sendable [weak self] (ad, error) in
            // The ad has just been created for us: nobody else uses it while it's handed over.
            nonisolated(unsafe) let ad = ad
            DispatchQueue.main.async { self?.didLoad(ad, error: error) }
        }
    }

    private func didLoad(_ ad: GADInterstitialAd?, error: (any Error)?) {
        if let error {
            print("Failed to load interstitial ad with error: \(error.localizedDescription)")
            interstitial = nil
            delegate?.adFullscreenProvider(self, didFailToReceiveAdWithError: error)
        } else {
            interstitial = ad
            interstitial?.fullScreenContentDelegate = self
            delegate?.adFullscreenProviderDidReceiveAd(self)
        }

        isLoadingAd = false
    }

    public func present() {
        guard
            let rootViewController,
            let interstitial
        else {
            return
        }

        guard isReady else {
            if !isLoadingAd {
                load()
            }

            return
        }

        interstitial.present(fromRootViewController: rootViewController)
    }
    
}

extension AdmobAdInterstitialProvider : GADFullScreenContentDelegate {
    public func ad(_ ad: GADFullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        print("interstitial:didFailToReceiveAdWithError: \(error.localizedDescription)")
        interstitial = nil
        delegate?.adFullscreenProvider(self, didFailToPresentFullScreenContentWithError: error)
    }

    public func adWillPresentFullScreenContent(_ ad: GADFullScreenPresentingAd) {
        delegate?.adFullscreenProviderWillPresentFullScreenContent(self)
    }

    public func adWillDismissFullScreenContent(_ ad: GADFullScreenPresentingAd) {
        delegate?.adFullscreenProviderWillDismissFullScreenContent(self)
    }

    public func adDidDismissFullScreenContent(_ ad: GADFullScreenPresentingAd) {
        delegate?.adFullscreenProviderDidDismissFullScreenContent(self)
        load()
    }
}
