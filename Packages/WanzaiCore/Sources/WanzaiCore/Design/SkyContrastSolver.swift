import Foundation

/// 1:1 Swift 6 port of Android `HomeSky.kt` WCAG worst-case contrast solver.
public struct RGBColor: Sendable, Equatable {
    public let r: Double
    public let g: Double
    public let b: Double
    public let a: Double

    public init(r: Double, g: Double, b: Double, a: Double = 1.0) {
        self.r = min(1, max(0, r))
        self.g = min(1, max(0, g))
        self.b = min(1, max(0, b))
        self.a = min(1, max(0, a))
    }

    public init(hex: UInt32, alpha: Double = 1.0) {
        self.init(
            r: Double((hex >> 16) & 0xFF) / 255.0,
            g: Double((hex >> 8) & 0xFF) / 255.0,
            b: Double(hex & 0xFF) / 255.0,
            a: alpha
        )
    }

    public var relativeLuminance: Double {
        func linear(_ c: Double) -> Double {
            c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }

    public func blended(over dst: RGBColor, alpha overrideAlpha: Double? = nil) -> RGBColor {
        let t = min(1, max(0, overrideAlpha ?? a))
        return RGBColor(
            r: dst.r * (1 - t) + r * t,
            g: dst.g * (1 - t) + g * t,
            b: dst.b * (1 - t) + b * t,
            a: 1.0
        )
    }
}

public enum SkyContrastSolver {
    public static let minPrimaryContrast = 4.5
    public static let minSecondaryContrast = 3.0

    public static let inkOnLight = RGBColor(hex: 0x1A1917)
    public static let inkOnDark = RGBColor(hex: 0xF2EFE7)
    public static let warnOnLight = RGBColor(hex: 0xB65E3D)
    public static let warnOnDark = RGBColor(hex: 0xE09270)

    public struct ResolvedInk: Sendable, Equatable {
        public let onLightFace: Bool
        public let mainHex: UInt32
        public let quietAlpha: Double
        public let warnHex: UInt32
        public let worstPrimaryContrast: Double
    }

    public static func wcagContrast(_ a: RGBColor, _ b: RGBColor) -> Double {
        let la = a.relativeLuminance
        let lb = b.relativeLuminance
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    public static func faceOverSky(sky: RGBColor, tint: RGBColor, alpha: Double) -> RGBColor {
        tint.blended(over: sky, alpha: alpha)
    }

    public static func resolveWorstCase(
        backdrops: [RGBColor],
        surfaceTint: RGBColor,
        faceAlpha: Double
    ) -> ResolvedInk {
        let faces = backdrops.map { faceOverSky(sky: $0, tint: surfaceTint, alpha: faceAlpha) }
        guard !faces.isEmpty else {
            return ResolvedInk(onLightFace: true, mainHex: 0x1A1917, quietAlpha: 0.74, warnHex: 0xB65E3D, worstPrimaryContrast: 21.0)
        }

        func margin(main: RGBColor, warm: RGBColor) -> (Double, Double) {
            let quiet = RGBColor(r: main.r, g: main.g, b: main.b, a: 0.74)
            var worstMargin = Double.greatestFiniteMagnitude
            var worstPrimary = Double.greatestFiniteMagnitude
            for face in faces {
                let cMain = wcagContrast(face, main)
                let cQuiet = wcagContrast(face, quiet.blended(over: face))
                let cWarm = wcagContrast(face, warm)
                worstPrimary = min(worstPrimary, cMain)
                worstMargin = min(worstMargin, min(cMain - minPrimaryContrast, min(cQuiet - minSecondaryContrast, cWarm - minSecondaryContrast)))
            }
            return (worstMargin, worstPrimary)
        }

        let (lightMargin, lightPrimary) = margin(main: inkOnLight, warm: warnOnLight)
        let (darkMargin, darkPrimary) = margin(main: inkOnDark, warm: warnOnDark)

        if lightMargin >= darkMargin {
            return ResolvedInk(onLightFace: true, mainHex: 0x1A1917, quietAlpha: 0.74, warnHex: 0xB65E3D, worstPrimaryContrast: lightPrimary)
        }
        return ResolvedInk(onLightFace: false, mainHex: 0xF2EFE7, quietAlpha: 0.74, warnHex: 0xE09270, worstPrimaryContrast: darkPrimary)
    }
}
