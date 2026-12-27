import SwiftUI
import UIKit
import WanzaiCore

public extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: alpha)
    }
}

public enum WanzaiBrand {
    public static let qingdaiTeal = Color(uiColor: UIColor { traits in
        if traits.userInterfaceStyle == .dark {
            return UIColor(red: 0x7F / 255.0, green: 0xD1 / 255.0, blue: 0xC6 / 255.0, alpha: 1.0)
        }
        return UIColor(red: 0x2E / 255.0, green: 0x6B / 255.0, blue: 0x64 / 255.0, alpha: 1.0)
    })
    public static let lightTeal = Color(hex: 0x2E6B64)
    public static let darkModeAccent = Color(hex: 0x7FD1C6)
    public static let warmPaper = Color(hex: 0xF4F0E8)
    public static let ink = Color(hex: 0x1E2422)
}

public struct WanzaiBackgroundPalette: Sendable {
    public let lightStops: [Color]
    public let darkStops: [Color]
    public let cardLight: Color
    public let cardDark: Color

    public init(lightStops: [Color], darkStops: [Color], cardLight: Color, cardDark: Color) {
        self.lightStops = lightStops
        self.darkStops = darkStops
        self.cardLight = cardLight
        self.cardDark = cardDark
    }

    public func stops(for colorScheme: ColorScheme) -> [Color] { colorScheme == .dark ? darkStops : lightStops }
    public func paper(for colorScheme: ColorScheme) -> Color { stops(for: colorScheme).first ?? WanzaiBrand.warmPaper }
    public func cardSurface(for colorScheme: ColorScheme) -> Color { colorScheme == .dark ? cardDark : cardLight }

    public static func palette(for id: BackgroundPresetID) -> WanzaiBackgroundPalette {
        switch id {
        case .porcelain: return .init(lightStops: [0xF8FAFC, 0xF4F6F8, 0xECF0F4].map { Color(hex: $0) }, darkStops: [0x101213, 0x131617, 0x171A1B].map { Color(hex: $0) }, cardLight: Color(hex: 0xFBFCFE), cardDark: Color(hex: 0x222526))
        case .cream: return .init(lightStops: [0xFCFAF5, 0xF8F5EE, 0xF1ECE1].map { Color(hex: $0) }, darkStops: [0x14120E, 0x171410, 0x1B1813].map { Color(hex: $0) }, cardLight: Color(hex: 0xFFFCF6), cardDark: Color(hex: 0x26221C))
        case .mist: return .init(lightStops: [0xF7F8FA, 0xF2F3F6, 0xEAEDF1].map { Color(hex: $0) }, darkStops: [0x101112, 0x131415, 0x171819].map { Color(hex: $0) }, cardLight: Color(hex: 0xFCFCFD), cardDark: Color(hex: 0x222324))
        case .sakura: return .init(lightStops: [0xFDF8F9, 0xFBF2F4, 0xF6E9EC].map { Color(hex: $0) }, darkStops: [0x150F12, 0x181215, 0x1C1619].map { Color(hex: $0) }, cardLight: Color(hex: 0xFFFCFE), cardDark: Color(hex: 0x271F23))
        case .lake: return .init(lightStops: [0xF7FBFD, 0xF0F6FB, 0xE7F0F7].map { Color(hex: $0) }, darkStops: [0x0E1215, 0x111619, 0x151B1F].map { Color(hex: $0) }, cardLight: Color(hex: 0xFBFDFE), cardDark: Color(hex: 0x202830))
        }
    }
}

public enum WanzaiMotion {
    public static let springSettle: Animation = .spring(response: 0.42, dampingFraction: 1.0)
    public static let springPress: Animation = .spring(response: 0.22, dampingFraction: 1.0)
    public static let springReturn: Animation = .spring(response: 0.38, dampingFraction: 1.0)
    public static let pressScale: CGFloat = 0.96
}

@MainActor
public enum WanzaiHaptics {
    public static func tap() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    public static func select() { UIImpactFeedbackGenerator(style: .soft).impactOccurred() }
    public static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
}

public struct WanzaiPageBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    public let preset: BackgroundPresetID
    public init(preset: BackgroundPresetID) { self.preset = preset }
    public var body: some View {
        let palette = WanzaiBackgroundPalette.palette(for: preset)
        ZStack(alignment: .top) {
            LinearGradient(colors: palette.stops(for: colorScheme), startPoint: .topLeading, endPoint: .bottomTrailing)
            if colorScheme != .dark {
                LinearGradient(colors: [Color(hex: 0xDCEFF0, alpha: 0.16), .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: 190).allowsHitTesting(false)
            }
        }.ignoresSafeArea()
    }
}

public struct WanzaiPressScaleButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? WanzaiMotion.pressScale : 1)
            .animation(reduceMotion ? nil : WanzaiMotion.springPress, value: configuration.isPressed)
    }
}
