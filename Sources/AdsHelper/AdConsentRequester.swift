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
    func requestConsents(completion: @escaping (Bool) -> Void)
}

/// The User Messaging Platform by Google.
struct UMPAdConsentRequester: AdConsentRequester {
    /// The view controller that presents the form.
    let presenter: () -> UIViewController?

    var canRequestAds: Bool {
        UMPConsentInformation.sharedInstance.canRequestAds
    }

    func requestConsents(completion: @escaping (Bool) -> Void) {
        let complete = { (error: Error?) in
            if let error {
                print("Consent error: \(error.localizedDescription)")
            }

            DispatchQueue.main.async { completion(error == nil) }
        }

        UMPConsentInformation.sharedInstance.requestConsentInfoUpdate(with: nil) { error in
            guard error == nil else { return complete(error) }
            guard let presenter = presenter() else {
                return DispatchQueue.main.async { completion(false) }
            }

            UMPConsentForm.loadAndPresentIfRequired(from: presenter, completionHandler: complete)
        }
    }
}
