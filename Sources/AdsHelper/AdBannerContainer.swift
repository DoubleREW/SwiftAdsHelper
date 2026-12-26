//
//  AdBannerContainer.swift
//  DataAssistant
//
//  Created by Fausto Ristagno on 10/01/24.
//

import SwiftUI
import GoogleMobileAds
import UIFoundation

/// Where the banner sits at the bottom of the content.
public enum AdBannerPlacement: Equatable, Sendable {
    /// Attached to the bottom of the safe area; its background also fills the area below it, down to the
    /// bottom edge of the screen.
    case attached
    /// Floating `spacing` points above the bottom of the safe area, e.g. above the floating tab bar (and its
    /// bottom accessory) of iOS 26. Its background covers the banner only, so the content stays visible
    /// around it. The banner stays behind the keyboard when it's shown, and the content doesn't avoid the
    /// keyboard: use it for content that has no text fields of its own.
    case floating(spacing: CGFloat = 8)

    var spacing: CGFloat {
        switch self {
        case .attached: 0
        case .floating(let spacing): spacing
        }
    }
}

struct AdBannerContainer: ViewModifier {

    private var isNavigationView: Bool = false
    private var placement: AdBannerPlacement

    @Environment(AdManager.self)
    private var adManager
    @State
    private var isBannerLoaded: Bool = false
    @State
    private var bannerSize: CGSize = .zero

    init(isNavigationView: Bool = false, placement: AdBannerPlacement = .attached) {
        self.isNavigationView = isNavigationView
        self.placement = placement
    }

    /// The space the banner takes at the bottom of the content.
    private var bannerInset: CGFloat {
        bannerSize.height + placement.spacing
    }

    @ViewBuilder
    func body(content: Self.Content) -> some View {
        if adManager.canShowBannerAds {
            let paddedContent = content
                .safeAreaPadding((isBannerLoaded && !isNavigationView) ? .bottom : [], bannerInset)
                .addAdditionalBottomPadding((isBannerLoaded && isNavigationView) ? bannerInset : 0)
            switch placement {
            case .attached:
                paddedContent
                    .overlay(banner, alignment: .bottom)
            case .floating(let spacing):
                // A floating banner stays put behind the keyboard instead of moving above it, where it would be
                // easy to tap by accident. SwiftUI lets only the whole container ignore the keyboard, not the
                // banner alone, so the content doesn't avoid the keyboard either.
                paddedContent
                    .overlay(alignment: .bottom) {
                        banner
                            .padding(.bottom, spacing)
                    }
                    .ignoresSafeArea(.keyboard, edges: .bottom)
            }
        } else {
            content
        }
    }

    @ViewBuilder
    private var banner: some View {
        let bannerView = AdBannerView(bannerLoaded: $isBannerLoaded, bannerSize: $bannerSize)
        Group {
            if placement == .attached {
                bannerView.background(Material.regular)
            } else {
                bannerView.background(Material.regular, ignoresSafeAreaEdges: [])
            }
        }
        .opacity(isBannerLoaded ? 1 : 0)
        .allowsHitTesting(isBannerLoaded)
        .frame(maxWidth: .infinity, maxHeight: bannerSize.height)
    }
}

public extension View {
    func adBannerContainer(placement: AdBannerPlacement = .attached) -> some View {
        return self.modifier(AdBannerContainer(placement: placement))
    }

    func adBannerNavContainer(placement: AdBannerPlacement = .attached) -> some View {
        return self.modifier(AdBannerContainer(isNavigationView: true, placement: placement))
    }
}

#if DEBUG
#Preview("Stack") {
    NavigationStack {
        List {
            ForEach(0..<20, id: \.self) { i in
                NavigationLink(String("Row: \(i)")) {
                    Text(verbatim: "Selection: \(i)")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .navigationTitle(String("Row \(i)"))
                        .adBannerContainer()
                }
            }
        }
        .navigationTitle(String("My List"))
        .adBannerContainer()
    }
    .adBannerContext()
    .environment(AdManager.testManager)
}

#Preview("Sheet") {
    NavigationStack {
        List {
            Text(verbatim: "View")
        }
        .adBannerContainer()
        .navigationTitle(String("My List"))
        .sheet(isPresented: .constant(true), content: {
            NavigationView {
                List {
                    Text(verbatim: "Sheet")
                }
            }
            .adBannerContainer()
        })
    }
    .adBannerContext()
    .environment(AdManager.testManager)
}


#Preview("Tabs") {
    TabView {
        NavigationStack {
            List {
                ForEach(0..<20, id: \.self) { i in
                    NavigationLink(String("Tab 1 row: \(i)")) {
                        Text(verbatim: "Selection: \(i)")
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .navigationTitle(String("Tab 1 row \(i)"))
                            .additionalBottomPadding()
                    }
                }
            }
            .additionalBottomPadding()
            .navigationTitle(String("My List"))
        }
        .adBannerNavContainer()
        .tabItem { Label(String("Tab 1"), image: "gear") }
        
        NavigationStack {
            List {
                ForEach(0..<20, id: \.self) { i in
                    NavigationLink(String("Tab 2 row: \(i)")) {
                        Text(verbatim: "Selection: \(i)")
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .additionalBottomPadding()
                            .navigationTitle(String("Tab 2 Row \(i)"))
                    }
                }
            }
            .additionalBottomPadding()
            .navigationTitle(String("My List"))
        }
        .adBannerNavContainer()
        .tabItem { Label(String("Tab 2"), image: "gear") }
    }
    .adBannerContext()
    .environment(AdManager.testManager)
}
#endif
