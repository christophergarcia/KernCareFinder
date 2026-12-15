import SwiftUI
import UIKit

/// Official Kern County brand palette (Kern County Brand Standards Guide):
/// Primary Dark Blue / Navy `#093547` (Pantone 302) and Accent Green `#80A43F`.
enum KernTheme {
    static let navyUIColor = UIColor(red: 9 / 255, green: 53 / 255, blue: 71 / 255, alpha: 1)
    static let greenUIColor = UIColor(red: 128 / 255, green: 164 / 255, blue: 63 / 255, alpha: 1)
    static let markerGlyphUIColor = UIColor(red: 184 / 255, green: 224 / 255, blue: 112 / 255, alpha: 1)

    static let navy = Color(uiColor: navyUIColor)
    static let green = Color(uiColor: greenUIColor)

    /// High-contrast interactive tint adapting for Dark Mode legibility.
    static let interactiveTint = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 98 / 255, green: 180 / 255, blue: 212 / 255, alpha: 1)
            : navyUIColor
    })

    /// Readable Kern Green for icons, badges, and secondary accents on light and dark surfaces.
    static let accentGreen = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 158 / 255, green: 198 / 255, blue: 88 / 255, alpha: 1)
            : UIColor(red: 82 / 255, green: 112 / 255, blue: 32 / 255, alpha: 1)
    })

    /// Kern County Green fill calibrated for crisp white foreground glyphs and button labels.
    static let greenFill = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 110 / 255, green: 144 / 255, blue: 50 / 255, alpha: 1)
            : UIColor(red: 96 / 255, green: 128 / 255, blue: 40 / 255, alpha: 1)
    })

    static let chipUnselectedBackground = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 19 / 255, green: 69 / 255, blue: 90 / 255, alpha: 0.72)
            : navyUIColor.withAlphaComponent(0.08)
    })

    static let badgeBackground = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? greenUIColor.withAlphaComponent(0.22)
            : greenUIColor.withAlphaComponent(0.16)
    })

    static let badgeBorder = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? greenUIColor.withAlphaComponent(0.45)
            : greenUIColor.withAlphaComponent(0.35)
    })
}

extension ServiceType {
    var symbolName: String {
        switch self {
        case .crisis: return "cross.case.fill"
        case .inpatient: return "bed.double.fill"
        case .residential: return "house.fill"
        case .outpatient: return "stethoscope"
        case .substanceUse: return "leaf.fill"
        case .youth: return "figure.2.and.child.holdinghands"
        }
    }
}
