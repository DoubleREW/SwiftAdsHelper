//
//  AdConsentRequester.swift
//

import UIKit
import UserMessagingPlatform

/// Asks for the consents needed to request ads.
protocol AdConsentRequester {
    /// Whether the consents, also those of a previous launch, allow to request ads.
    var canRequestAds: Bool { get }

    /// Updates the consents, showing the form if it's required.
    /// - Parameter completion: Called once, on the main queue. `false` if the consents could not be gathered.
    func requestConsents(completion: @escaping @MainActor @Sendable (Bool) -> Void)
}

/// The User Messaging Platform by Google.
struct UMPAdConsentRequester: AdConsentRequester {
    /// The view controller that presents the form.
    let presenter: () -> UIViewController?

    var canRequestAds: Bool {
        UMPConsentInformation.sharedInstance.canRequestAds
    }

    func requestConsents(completion: @escaping @MainActor @Sendable (Bool) -> Void) {
        // Google doesn't say on which thread it calls back: `@Sendable` closures don't assume the main one.
        UMPConsentInformation.sharedInstance.requestConsentInfoUpdate(with: nil) { @Sendable error in
            DispatchQueue.main.async {
                guard isSuccess(error), let presenter = presenter() else { return completion(false) }

                UMPConsentForm.loadAndPresentIfRequired(from: presenter) { @Sendable error in
                    DispatchQueue.main.async { completion(isSuccess(error)) }
                }
            }
        }
    }

    private func isSuccess(_ error: (any Error)?) -> Bool {
        guard let error else { return true }

        print("Consent error: \(error.localizedDescription)")
        return false
    }
}
