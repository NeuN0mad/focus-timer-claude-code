import SwiftUI
import UIKit

/// Deep's visual identity: a dark ocean background with a lagoon-to-iris accent.
enum Brand {
    static let lagoonHex = "34D1C6"
    static let irisHex = "8B7CFF"
    static let breakHex = "5BD68A"
    static let longBreakHex = "4BA8FF"

    static let lagoon = Color(hex: lagoonHex)
    static let iris = Color(hex: irisHex)
    static let gradient = LinearGradient(colors: [lagoon, iris], startPoint: .topLeading, endPoint: .bottomTrailing)

    /// Main background. Near-black navy in dark mode, soft mist in light mode.
    static let background = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .light ? UIColor(hex: "F3F5FA") : UIColor(hex: "0A0E1F")
    })

    /// Raised surfaces such as cards.
    static let card = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .light ? UIColor(hex: "FFFFFF") : UIColor(hex: "151A2E")
    })

    /// Ring and accent color for a timer kind. Focus uses the project color when there is one.
    static func color(for kind: TimerState.Kind, projectHex: String?) -> Color {
        switch kind {
        case .focus: Color(hex: projectHex ?? lagoonHex)
        case .shortBreak: Color(hex: breakHex)
        case .longBreak: Color(hex: longBreakHex)
        }
    }
}

/// The colors a project can have. Each one is easy to tell apart on a dark background.
struct ProjectColor: Identifiable, Hashable, Sendable {
    let name: String
    let hex: String
    var id: String { hex }

    static let all: [ProjectColor] = [
        ProjectColor(name: "Lagoon", hex: "34D1C6"),
        ProjectColor(name: "Iris", hex: "8B7CFF"),
        ProjectColor(name: "Coral", hex: "FF7A6B"),
        ProjectColor(name: "Amber", hex: "FFB547"),
        ProjectColor(name: "Leaf", hex: "5BD68A"),
        ProjectColor(name: "Sky", hex: "4BA8FF"),
        ProjectColor(name: "Rose", hex: "FF6FAE"),
        ProjectColor(name: "Slate", hex: "9AA5B8"),
    ]

    static func name(for hex: String) -> String {
        all.first { $0.hex == hex }?.name ?? "Custom"
    }
}

private func rgbComponents(_ hex: String) -> (Double, Double, Double) {
    let cleaned = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
    let value = UInt64(cleaned, radix: 16) ?? 0
    return (
        Double((value >> 16) & 0xFF) / 255,
        Double((value >> 8) & 0xFF) / 255,
        Double(value & 0xFF) / 255
    )
}

extension Color {
    init(hex: String) {
        let (r, g, b) = rgbComponents(hex)
        self.init(.sRGB, red: r, green: g, blue: b)
    }
}

extension UIColor {
    convenience init(hex: String) {
        let (r, g, b) = rgbComponents(hex)
        self.init(red: r, green: g, blue: b, alpha: 1)
    }
}
