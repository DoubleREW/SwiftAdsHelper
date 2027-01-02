//
//  SceneDisconnectObserver.swift
//

import Combine
import UIKit

/// Runs an action when a window has been closed, or when the system has discarded it from the background.
struct SceneDisconnectObserver {
    private let subscription: AnyCancellable

    /// - Parameter action: It must not capture strongly the owner of the observer.
    init(scene: UIScene, action: @escaping () -> Void) {
        subscription = NotificationCenter.default
            .publisher(for: UIScene.didDisconnectNotification, object: scene)
            .first()
            .sink { _ in action() }
    }
}
