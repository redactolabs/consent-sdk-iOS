import UIKit

private final class SDKBundleToken {}

enum SDKResources {
    static let bundle: Bundle = {
        #if SWIFT_PACKAGE
        return Bundle.module
        #else
        let container = Bundle(for: SDKBundleToken.self)
        if let url = container.url(forResource: "RedactoConsentSDK", withExtension: "bundle"),
           let bundle = Bundle(url: url) {
            return bundle
        }
        return container
        #endif
    }()

    static let redactoLogo: UIImage? = UIImage(named: "redacto-logo", in: bundle, with: nil)
    static let poweredByRedacto: UIImage? = UIImage(named: "powered-by-redacto", in: bundle, with: nil)
}
