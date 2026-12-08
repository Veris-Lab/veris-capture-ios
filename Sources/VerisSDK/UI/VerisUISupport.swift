import UIKit

// Internal copies of the 1.4 public UI types the ported capture-screen views need.
// Kept internal in 1.3.x so a patch release adds no public API.

/// Capture-screen branding (Android `BrandingTier`), from the server's `capture_branding`:
/// "required" → Veris only, "cobrand" → Powered by Veris (+ client name), "removed" → client only.
enum BrandingTier: String {
    case verisOnly  = "veris_only"
    case coBrand    = "cobrand"
    case clientOnly = "client_only"

    /// Map the server's `capture_branding` value. Unknown / absent → Veris only (as Android).
    static func fromCaptureBranding(_ raw: String?) -> BrandingTier {
        switch raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "cobrand", "co_brand": return .coBrand
        case "removed":             return .clientOnly
        default:                    return .verisOnly
        }
    }

    /// Wire value for the offline license cache (`capture_branding`).
    var captureBrandingWire: String {
        switch self {
        case .verisOnly:  return "required"
        case .coBrand:    return "cobrand"
        case .clientOnly: return "removed"
        }
    }
}

/// Capture UI theme. 1.3.x has no theming API, so the Veris defaults always apply.
struct VerisTheme {
    var primaryColor = UIColor(verisHex: 0x2563EB)
    var backgroundColor = UIColor(verisHex: 0xFAFAFA)
    var pillBackground = UIColor(verisHex: 0x17191C)
    var pillTextColor = UIColor.white
    var successColor = UIColor(verisHex: 0x16A34A)
    var borderColor = UIColor(verisHex: 0x2563EB)
    var textColor = UIColor(verisHex: 0x111827)
    var fontFamily: String?
}

extension UIColor {
    /// Opaque sRGB colour from a 24-bit hex literal.
    convenience init(verisHex hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}
