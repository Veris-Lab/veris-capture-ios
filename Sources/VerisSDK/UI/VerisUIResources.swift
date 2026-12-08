import UIKit
import CoreText

/// Resource lookup for UI assets. SPM `.process("Resources")` flattens sub-folders while the
/// CocoaPods resource bundle keeps them, so look in the sub-folder first, then flat.
enum VerisUIResources {
    static func url(_ name: String, _ ext: String, subdirectory: String) -> URL? {
        VerisResources.bundle.url(forResource: name, withExtension: ext, subdirectory: subdirectory)
            ?? VerisResources.url(forResource: name, withExtension: ext)
    }

    private static let registerOnce: Void = {
        for name in ["nunito_black", "dm_sans"] {
            if let u = url(name, "ttf", subdirectory: "fonts") {
                CTFontManagerRegisterFontsForURL(u as CFURL, .process, nil)
            }
        }
    }()

    /// Veris wordmark font (Android R.font.nunito_black → dm_sans → system heavy).
    static func wordmarkFont(size: CGFloat) -> UIFont {
        _ = registerOnce
        return UIFont(name: "Nunito-Black", size: size)
            ?? UIFont(name: "DMSans-Black", size: size)
            ?? .systemFont(ofSize: size, weight: .heavy)
    }

    /// Client-name font (Android R.font.dm_sans, bold or regular).
    static func clientFont(size: CGFloat, bold: Bool) -> UIFont {
        _ = registerOnce
        return UIFont(name: bold ? "DMSans-Bold" : "DMSans-Regular", size: size)
            ?? .systemFont(ofSize: size, weight: bold ? .bold : .regular)
    }
}
