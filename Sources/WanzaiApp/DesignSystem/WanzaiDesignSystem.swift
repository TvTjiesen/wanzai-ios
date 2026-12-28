import SwiftUI
import UIKit
import WanzaiCore

public extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: alpha)
    }
}

public enum WanzaiBrand {
    /// Android true-source brand accent (`DesignTokens.kt` `Tone.ok`): Indigo `#3E4E9E` / dark `#8E9CE8`.
    public static let indigo = Color(uiColor: UIColor { traits in
        if traits.userInterfaceStyle == .dark {
            return UIColor(red: 0x8E / 255.0, green: 0x9C / 255.0, blue: 0xE8 / 255.0, alpha: 1.0)
        }
        return UIColor(red: 0x3E / 255.0, green: 0x4E / 255.0, blue: 0x9E / 255.0, alpha: 1.0)
    })
    /// Compatibility alias pointing to the active Indigo brand token so existing call sites stay green.
    public static let qingdaiTeal = indigo
    public static let lightIndigo = Color(hex: 0x3E4E9E)
    public static let darkModeAccent = Color(hex: 0x8E9CE8)
    public static let warn = Color(uiColor: UIColor { traits in
        if traits.userInterfaceStyle == .dark {
            return UIColor(red: 0xE0 / 255.0, green: 0x92 / 255.0, blue: 0x70 / 255.0, alpha: 1.0)
        }
        return UIColor(red: 0xB6 / 255.0, green: 0x5E / 255.0, blue: 0x3D / 255.0, alpha: 1.0)
    })
    public static let quiet = Color(uiColor: UIColor { traits in
        if traits.userInterfaceStyle == .dark {
            return UIColor(red: 0xA3 / 255.0, green: 0xA9 / 255.0, blue: 0xAF / 255.0, alpha: 1.0)
        }
        return UIColor(red: 0x66 / 255.0, green: 0x6B / 255.0, blue: 0x71 / 255.0, alpha: 1.0)
    })
    public static let warmPaper = Color(hex: 0xF4F6F8)
    public static let ink = Color(uiColor: UIColor { traits in
        if traits.userInterfaceStyle == .dark {
            return UIColor(red: 0xF2 / 255.0, green: 0xEF / 255.0, blue: 0xE7 / 255.0, alpha: 1.0)
        }
        return UIColor(red: 0x1A / 255.0, green: 0x19 / 255.0, blue: 0x17 / 255.0, alpha: 1.0)
    })
}

/// Android `DesignTokens.kt` calibrated typography ladder.
public enum WanzaiType {
    public static let homeDate: CGFloat = 26
    public static let homeDateCompact: CGFloat = 24
    public static let homeFocus: CGFloat = 20
    public static let body: CGFloat = 15
    public static let secondary: CGFloat = 13
    public static let caption: CGFloat = 11
    public static let micro: CGFloat = 10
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
    /// Matches Android `BackgroundPresets.kt:99`: `lightStops[1]` in light mode, `darkStops.last` in dark mode.
    public func paper(for colorScheme: ColorScheme) -> Color {
        if colorScheme == .dark {
            return darkStops.last ?? Color(hex: 0x171A1B)
        }
        return lightStops.indices.contains(1) ? lightStops[1] : (lightStops.first ?? WanzaiBrand.warmPaper)
    }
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

public enum WanzaiPrefsKeys {
    public static let skyPreset = "wanzai_sky_preset"
    public static let showWeekend = "wanzai_show_weekend"
}

public enum SkyPresetID: String, CaseIterable, Identifiable, Sendable {
    case auto, morning, dusk, night, slate, aurora, blossom

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .auto: "跟随时间"
        case .morning: "清晨"
        case .dusk: "黄昏"
        case .night: "夜航"
        case .slate: "青灰"
        case .aurora: "极光"
        case .blossom: "樱雾"
        }
    }
    public var hint: String {
        switch self {
        case .auto: "随时光流转，自动变换天色"
        case .morning: "浅蓝晨光，柔和清透"
        case .dusk: "暮蓝与暖橙交融"
        case .night: "深蓝夜空，静谧月色"
        case .slate: "沉静青灰，山影如墨"
        case .aurora: "紫色天幕，金色微光"
        case .blossom: "玫瑰暮色，轻柔樱雾"
        }
    }
}

public struct SkyLook: Sendable {
    public let top: Color
    public let mid: Color?
    public let bottom: Color
    public let ridgeFar: Color
    public let ridgeNear: Color
    public let ink: Color
    public let lightIcons: Bool
    private let topHex: UInt32
    private let midHex: UInt32?
    private let bottomHex: UInt32

    private init(top: UInt32, mid: UInt32? = nil, bottom: UInt32, ridgeFar: UInt32, ridgeNear: UInt32, ink: Color, lightIcons: Bool) {
        self.top = Color(hex: top)
        self.mid = mid.map { Color(hex: $0) }
        self.bottom = Color(hex: bottom)
        self.ridgeFar = Color(hex: ridgeFar)
        self.ridgeNear = Color(hex: ridgeNear)
        self.ink = ink
        self.lightIcons = lightIcons
        topHex = top; midHex = mid; bottomHex = bottom
    }

    public func color(at f: Double) -> Color {
        let x = f.isFinite ? min(1, max(0, f)) : 0
        func channel(_ hex: UInt32, _ shift: UInt32) -> Double { Double((hex >> shift) & 0xFF) / 255 }
        func component(_ shift: UInt32) -> Double {
            let a = channel(topHex, shift), b = channel(bottomHex, shift)
            let m = midHex.map { channel($0, shift) } ?? (a + (b - a) * 0.46)
            return x <= 0.46 ? a + (m - a) * (x / 0.46) : m + (b - m) * ((x - 0.46) / 0.54)
        }
        return Color(.sRGB, red: component(16), green: component(8), blue: component(0), opacity: 1)
    }

    public static func of(_ preset: SkyPresetID, hour: Int = Calendar.current.component(.hour, from: Date())) -> SkyLook {
        switch preset {
        case .morning:
            return .init(top: 0xA9C0DC, bottom: 0xF4F4F7, ridgeFar: 0x8297B5, ridgeNear: 0x617593, ink: Color(hex: 0x1A1917), lightIcons: false)
        case .dusk:
            return .init(top: 0x46517A, bottom: 0xECA47B, ridgeFar: 0x343D5A, ridgeNear: 0x202840, ink: .white, lightIcons: true)
        case .night:
            return .init(top: 0x0A1226, bottom: 0x263252, ridgeFar: 0x111A30, ridgeNear: 0x070B16, ink: .white, lightIcons: true)
        case .slate:
            return .init(top: 0x131F25, mid: 0x22373C, bottom: 0x2C3A3E, ridgeFar: 0x0D171B, ridgeNear: 0x070D10, ink: .white, lightIcons: true)
        case .aurora:
            return .init(top: 0x2A1D4A, mid: 0x6A3F9E, bottom: 0xE9B44C, ridgeFar: 0x231838, ridgeNear: 0x150E22, ink: .white, lightIcons: true)
        case .blossom:
            return .init(top: 0x3C2333, mid: 0xA75B79, bottom: 0xF7E3EA, ridgeFar: 0x321C2A, ridgeNear: 0x1F1119, ink: .white, lightIcons: true)
        case .auto:
            switch hour {
            case 5...7:
                return .init(top: 0x8EA7CE, bottom: 0xF7EEF2, ridgeFar: 0x6D7E9E, ridgeNear: 0x4F5F78, ink: Color(hex: 0x1A1917), lightIcons: false)
            case 8...16:
                return .init(top: 0xA9CBD8, mid: 0xC9DEE5, bottom: 0xF4F6FA, ridgeFar: 0x4A676C, ridgeNear: 0x354D50, ink: Color(hex: 0x1A1917), lightIcons: false)
            case 17...19:
                return .init(top: 0x4A5578, bottom: 0xF0A97A, ridgeFar: 0x3A4360, ridgeNear: 0x252E47, ink: .white, lightIcons: true)
            case 20...22:
                return .init(top: 0x1B2545, bottom: 0x3D4A72, ridgeFar: 0x232C4A, ridgeNear: 0x141B32, ink: .white, lightIcons: true)
            default:
                return .init(top: 0x141C36, mid: 0x1F2A4A, bottom: 0x2E3A5E, ridgeFar: 0x101A33, ridgeNear: 0x070B1C, ink: .white, lightIcons: true)
            }
        }
    }
}

public struct HomeSkyView: View {
    private let preset: SkyPresetID
    private let height: CGFloat
    private let pullExtra: CGFloat
    private let pageBackground: Color
    private let hourOverride: Int?

    public init(preset: SkyPresetID, height: CGFloat = 264, pullExtra: CGFloat = 0, pageBackground: Color, hourOverride: Int? = nil) {
        self.preset = preset; self.height = height; self.pullExtra = pullExtra
        self.pageBackground = pageBackground; self.hourOverride = hourOverride
    }

    public var body: some View {
        let hour = hourOverride ?? Calendar.current.component(.hour, from: Date())
        let look = SkyLook.of(preset, hour: hour)
        let nocturnal = preset == .night || preset == .slate || preset == .aurora || (preset == .auto && !(5...19).contains(hour))
        let clampedExtra = min(180, max(0, pullExtra))
        let pullBlur = min(18, clampedExtra * 0.10)
        ZStack {
            // Unblurred base guarantees blurred edges never bleed paper white during overscroll pull.
            skyLayer(look: look, nocturnal: nocturnal)
            if pullBlur > 0.25 {
                skyLayer(look: look, nocturnal: nocturnal)
                    .blur(radius: pullBlur)
            }
        }
        .frame(height: max(0, height + clampedExtra))
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func skyLayer(look: SkyLook, nocturnal: Bool) -> some View {
        GeometryReader { geometry in
            let w = geometry.size.width
            let h = geometry.size.height
            ZStack {
                LinearGradient(stops: [
                    .init(color: look.top, location: 0),
                    .init(color: look.mid ?? look.color(at: 0.46), location: 0.46),
                    .init(color: look.bottom, location: 1)
                ], startPoint: .top, endPoint: .bottom)
                celestialGlow(nocturnal: nocturnal, width: w, height: h)
                ridge(width: w, height: h, near: false).fill(look.ridgeFar)
                ridge(width: w, height: h, near: true).fill(look.ridgeNear)
                // Smoothstep feather over bottom 24% into the exact page paper stop.
                LinearGradient(stops: (0...48).map { index in
                    let t = Double(index) / 48
                    return Gradient.Stop(color: pageBackground.opacity(t * t * (3 - 2 * t)), location: CGFloat(0.76 + 0.24 * t))
                }, startPoint: .top, endPoint: .bottom)
            }
        }
    }

    private func celestialGlow(nocturnal: Bool, width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [
                    (nocturnal ? Color(hex: 0xDCE9FF) : Color(hex: 0xFFEAC5)).opacity(nocturnal ? 0.22 : 0.38), .clear
                ], center: .center, startRadius: 0, endRadius: height * 0.29))
                .frame(width: height * 0.58, height: height * 0.58)
                .position(x: width * 0.78, y: height * 0.25)
            Circle()
                .fill((nocturnal ? Color(hex: 0xE7EEFA) : Color(hex: 0xFFF0D3)).opacity(nocturnal ? 0.85 : 0.58))
                .frame(width: nocturnal ? 14 : 27, height: nocturnal ? 14 : 27)
                .blur(radius: nocturnal ? 0.25 : 4)
                .position(x: width * 0.78, y: height * 0.25)
            if nocturnal {
                Canvas { context, size in
                    let stars: [CGPoint] = [.init(x: 0.12, y: 0.15), .init(x: 0.31, y: 0.29), .init(x: 0.52, y: 0.11), .init(x: 0.66, y: 0.37), .init(x: 0.91, y: 0.13)]
                    for (index, point) in stars.enumerated() {
                        let r: CGFloat = index.isMultiple(of: 2) ? 0.9 : 0.6
                        context.fill(Path(ellipseIn: CGRect(x: point.x * size.width - r, y: point.y * size.height - r, width: r * 2, height: r * 2)), with: .color(.white.opacity(0.55)))
                    }
                }
            }
        }
    }

    private func ridge(width w: CGFloat, height h: CGFloat, near: Bool) -> Path {
        Path { path in
            path.move(to: CGPoint(x: 0, y: h * (near ? 0.82 : 0.73)))
            if near {
                path.addCurve(to: CGPoint(x: w * 0.52, y: h * 0.79), control1: CGPoint(x: w * 0.18, y: h * 0.66), control2: CGPoint(x: w * 0.32, y: h * 0.91))
                path.addCurve(to: CGPoint(x: w, y: h * 0.80), control1: CGPoint(x: w * 0.74, y: h * 0.63), control2: CGPoint(x: w * 0.87, y: h * 0.75))
            } else {
                path.addCurve(to: CGPoint(x: w * 0.49, y: h * 0.70), control1: CGPoint(x: w * 0.15, y: h * 0.56), control2: CGPoint(x: w * 0.29, y: h * 0.62))
                path.addCurve(to: CGPoint(x: w, y: h * 0.65), control1: CGPoint(x: w * 0.70, y: h * 0.81), control2: CGPoint(x: w * 0.80, y: h * 0.52))
            }
            path.addLine(to: CGPoint(x: w, y: h))
            path.addLine(to: CGPoint(x: 0, y: h))
            path.closeSubpath()
        }
    }
}

public struct CountdownRingView: View {
    private let minutes: Int
    private let fraction: Double
    private let trackColor: Color
    private let accentColor: Color
    private let unitLabel: String

    public init(minutes: Int, fraction: Double, trackColor: Color, accentColor: Color, unitLabel: String = "分") {
        self.minutes = minutes; self.fraction = fraction; self.trackColor = trackColor
        self.accentColor = accentColor; self.unitLabel = unitLabel
    }

    public var body: some View {
        ZStack {
            if fraction >= 0 {
                Circle().strokeBorder(trackColor, lineWidth: 4.4)
                Circle().trim(from: 0, to: fraction.isFinite ? CGFloat(min(1, max(0, fraction))) : 0)
                    .stroke(accentColor, style: StrokeStyle(lineWidth: 4.4, lineCap: .butt))
                    .padding(2.2)
                    .rotationEffect(.degrees(-90))
            }
            VStack(spacing: 0) {
                Text("\(min(999, max(0, minutes)))")
                    .font(.system(size: 12, weight: .bold)).monospacedDigit()
                Text(unitLabel).font(.system(size: 10))
            }
        }
        .frame(width: 49, height: 49)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(min(999, max(0, minutes)))\(unitLabel)")
    }
}

public enum WanzaiCoursePalette {
    /// Android `DesignTokens.kt` `Chip` spec: solid neutral face + 10 blue->purple->burgundy->ochre->steel spines.
    public static let faceLight = Color(hex: 0xE8ECF0)
    public static let faceDark = Color(hex: 0x2C2F2E)
    public static let edgeLight = Color(hex: 0xD9DFE5)
    public static let edgeDark = Color(hex: 0x3E4240)

    private static let spineLight: [UInt32] = [
        0x3E4E9E, 0x4A3F8C, 0x5F3E8A, 0x7A3E7A,
        0x8C3E62, 0x8C4248, 0x8C5238, 0x7A6030,
        0x4A5578, 0x3E6A8C
    ]
    private static let spineDark: [UInt32] = [
        0x8E9CE8, 0x9A8CE0, 0xAE8CDC, 0xC68CC0,
        0xD08CA0, 0xD4948C, 0xD0A07C, 0xC4B070,
        0x93A0C8, 0x84AECB
    ]

    public static func style(for courseID: Int, isDark: Bool) -> (background: Color, spine: Color, ink: Color) {
        let table = isDark ? spineDark : spineLight
        let index = Int(courseID.magnitude % UInt(table.count))
        let spine = Color(hex: table[index])
        let background = isDark ? faceDark : faceLight
        let ink = Color(hex: isDark ? 0xF2EFE7 : 0x1A1917)
        return (background, spine, ink)
    }
}
