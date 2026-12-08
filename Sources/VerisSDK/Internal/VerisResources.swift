import Foundation

/// Locates the SDK's resource bundle (anti-spoof model, privacy manifest) under both
/// Swift Package Manager (`Bundle.module`) and CocoaPods (`VerisCaptureResources.bundle`,
/// declared via `resource_bundles` in VerisCapture.podspec).
enum VerisResources {
    private final class Marker {}

    static let bundle: Bundle = {
        #if SWIFT_PACKAGE
        return Bundle.module
        #else
        let host = Bundle(for: Marker.self)
        if let url = host.url(forResource: "VerisCaptureResources", withExtension: "bundle"),
           let bundle = Bundle(url: url) {
            return bundle
        }
        return host
        #endif
    }()

    static func url(forResource name: String, withExtension ext: String) -> URL? {
        bundle.url(forResource: name, withExtension: ext)
    }
}
