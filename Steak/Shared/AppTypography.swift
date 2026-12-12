import SwiftUI
import CoreText

extension Font {
    /// Text and UI: Space Grotesk (bundled variable font, see `AppFonts`). Scales with Dynamic Type.
    static func steak(_ style: Font.TextStyle, weight: Font.Weight? = nil) -> Font {
        .custom(AppFonts.family, size: AppFonts.size(for: style), relativeTo: style)
            .weight(weight ?? (style == .headline ? .semibold : .regular))
    }

    /// Brand and big numbers: SF Pro Rounded. Small numbers inside rows stay in `steak`.
    static func steakNumber(_ style: Font.TextStyle, weight: Font.Weight = .heavy) -> Font {
        .system(style, design: .rounded, weight: weight)
    }

    /// Fixed-size variant for the one number that is bigger than any text style.
    static func steakNumber(size: CGFloat, weight: Font.Weight = .heavy) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

enum AppFonts {
    static let family = "Space Grotesk"

    /// Default point sizes of the iOS text styles, so `Font.steak` matches the old system sizes.
    static func size(for style: Font.TextStyle) -> CGFloat {
        switch style {
        case .largeTitle: 34
        case .title: 28
        case .title2: 22
        case .title3: 20
        case .headline, .body: 17
        case .callout: 16
        case .subheadline: 15
        case .footnote: 13
        case .caption: 12
        case .caption2: 11
        default: 17
        }
    }

    /// The project generates its Info.plist, so there is no `UIAppFonts`: register at launch instead.
    static func register() {
        guard let url = Bundle.main.url(forResource: "SpaceGrotesk", withExtension: "ttf") else {
            assertionFailure("SpaceGrotesk.ttf is not in the app bundle")
            return
        }
        var error: Unmanaged<CFError>?
        if !CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error),
           let error = error?.takeRetainedValue(),
           CFErrorGetCode(error) != CTFontManagerError.alreadyRegistered.rawValue {
            assertionFailure("Space Grotesk registration failed: \(error)")
        }
        // The variable font's default instance is the Light one.
        assert(UIFont(name: "SpaceGrotesk-Light", size: 12) != nil, "Space Grotesk was registered but UIKit cannot find it")
    }

    /// UIKit twin of `Font.steak`, for navigation bar titles (UIKit-drawn, they ignore SwiftUI fonts).
    static func uiFont(_ style: UIFont.TextStyle, weight: CGFloat) -> UIFont {
        // Base size at the default category: UIFontMetrics does the scaling, so don't start from an already scaled size.
        let size = UIFont.preferredFont(forTextStyle: style, compatibleWith: UITraitCollection(preferredContentSizeCategory: .large)).pointSize
        let wght = UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String)
        let descriptor = UIFontDescriptor(fontAttributes: [
            .family: family,
            wght: [2003265652: weight], // 'wght' axis tag
        ])
        return UIFontMetrics(forTextStyle: style).scaledFont(for: UIFont(descriptor: descriptor, size: size))
    }
}
