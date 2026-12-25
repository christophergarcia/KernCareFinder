import SwiftUI
import UIKit

/// Kern County navy and green, adjusted for contrast on system surfaces.
enum KernTheme {
    static let navyUIColor = UIColor(red: 9 / 255, green: 53 / 255, blue: 71 / 255, alpha: 1)
    static let markerGlyphUIColor = UIColor(red: 184 / 255, green: 224 / 255, blue: 112 / 255, alpha: 1)

    static let interactiveTint = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 124 / 255, green: 206 / 255, blue: 226 / 255, alpha: 1)
            : navyUIColor
    })

    static let secondaryText = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 186 / 255, green: 197 / 255, blue: 203 / 255, alpha: 1)
            : UIColor(red: 81 / 255, green: 96 / 255, blue: 105 / 255, alpha: 1)
    })

    static let accentGreen = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 174 / 255, green: 211 / 255, blue: 117 / 255, alpha: 1)
            : UIColor(red: 65 / 255, green: 105 / 255, blue: 39 / 255, alpha: 1)
    })

    static let crisisTint = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 255 / 255, green: 152 / 255, blue: 134 / 255, alpha: 1)
            : UIColor(red: 174 / 255, green: 53 / 255, blue: 37 / 255, alpha: 1)
    })

    static let greenFill = Color(red: 67 / 255, green: 107 / 255, blue: 41 / 255)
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
