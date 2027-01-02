//
//  AdsTrigger.swift
//
//
//  Created by Fausto Ristagno on 15/01/24.
//

import Foundation
import SwiftUI

public nonisolated enum AdsDisplayOrder : Sendable {
    case beforeAction
    case afterAction

    public static var defaultOrder: Self {
        AdsDisplayOrder.afterAction
    }
}

struct AdsTrigger {
    private let manager: AdInterstitialManager
    private let position: AdsDisplayOrder
    private let action: () async -> Void
    private let completion: (() async -> Void)?

    init(
        manager: AdInterstitialManager,
        position: AdsDisplayOrder = .defaultOrder,
        action: @escaping () async -> Void,
        completion: (() async -> Void)? = nil
    ) {
        self.manager = manager
        self.position = position
        self.action = action
        self.completion = completion
    }

    func fire() async {
        let completion = self.completion ?? {}

        if position == .beforeAction {
            if manager.trigger() {
                manager.onDismissAction = {
                    await action()
                    await completion()
                }
            } else {
                await action()
                await completion()
            }
        } else {
            await action()

            if manager.trigger() {
                manager.onDismissAction = {
                    await completion()
                }
            } else {
                await completion()
            }
        }
    }

    func callAsFunction() async {
        await fire()
    }
}

public typealias AdsTriggerHandler = @MainActor (
    AdsDisplayOrder,
    @escaping @MainActor () async -> Void,
    (@MainActor () async -> Void)?
) -> Void

private nonisolated struct AdsTriggerKey: EnvironmentKey {
    static let defaultValue: AdsTriggerHandler = { (_, action, completion) in
        Task {
            await action()

            if let completion {
                await completion()
            }
        }
    }
}

public typealias AdsAsyncTriggerHandler = @MainActor () -> Void

private nonisolated struct AdsAsyncTriggerKey: EnvironmentKey {
    static let defaultValue: AdsAsyncTriggerHandler = { }
}

public nonisolated extension EnvironmentValues {
    internal(set) var adsTrigger: AdsTriggerHandler {
        get { self[AdsTriggerKey.self] }
        set { self[AdsTriggerKey.self] = newValue }
    }

    internal(set) var adsAsyncTrigger: AdsAsyncTriggerHandler {
        get { self[AdsAsyncTriggerKey.self] }
        set { self[AdsAsyncTriggerKey.self] = newValue }
    }
}
