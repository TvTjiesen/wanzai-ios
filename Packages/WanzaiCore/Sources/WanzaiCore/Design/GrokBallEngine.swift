import Foundation

/// 1:1 Swift 6 port of Android `ui/design/ai/` (`AiBallState.kt`, `AiBallFacePolicy.kt`,
/// `AiBallInteraction.kt`, `HomeHeroFeedback.kt`).
/// Body/animation attribution: MIT Grok Ball (https://github.com/tycoding/grok-ball).
public enum GrokBallState: String, CaseIterable, Sendable, Equatable {
    case sleep
    case wakeUp
    case idle
    case curious
    case focus
    case thinking
    case busy
    case done
    case error
    case waiting
    case loading
    case searching

    public static func from(
        phase: HomeBallWorkPhase,
        isNight: Bool = false,
        hasOngoingClass: Bool = false,
        hasWaitingRollcall: Bool = false,
        hasUrgentTodo: Bool = false
    ) -> GrokBallState {
        if hasWaitingRollcall { return .waiting }
        switch phase {
        case .reading: return .loading
        case .waiting: return .waiting
        case .error: return .error
        case .unknown: return .sleep
        case .ready:
            if hasOngoingClass { return .focus }
            if hasUrgentTodo { return .thinking }
            if isNight { return .sleep }
            return .idle
        }
    }

    public var displayTitle: String {
        switch self {
        case .sleep: "休眠"
        case .wakeUp: "唤醒"
        case .idle: "空闲"
        case .curious: "好奇"
        case .focus: "专注"
        case .thinking: "思考"
        case .busy: "忙碌"
        case .done: "完成"
        case .error: "异常"
        case .waiting: "等待"
        case .loading: "读取中"
        case .searching: "检索中"
        }
    }
}

/// Parametric horizontal stadium eye spec normalized to diameter = 1.0, center = (0, 0).
/// Strictly parallel (zero inward tilt) per Android `AiBallFacePolicy.kt`.
public struct GrokBallFace: Sendable, Equatable {
    public let width: Double
    public let height: Double
    public let y: Double

    public static let defaultPointCount = 48
    public static let eyeCenterX = 0.145

    public init(width: Double, height: Double, y: Double) {
        self.width = width
        self.height = height
        self.y = y
    }

    public static func of(_ state: GrokBallState) -> GrokBallFace {
        switch state {
        case .sleep: GrokBallFace(width: 0.150, height: 0.014, y: 0.035)
        case .wakeUp: GrokBallFace(width: 0.095, height: 0.065, y: 0.015)
        case .idle: GrokBallFace(width: 0.090, height: 0.125, y: 0.000)
        case .curious: GrokBallFace(width: 0.112, height: 0.160, y: -0.025)
        case .focus: GrokBallFace(width: 0.130, height: 0.070, y: 0.000)
        case .thinking: GrokBallFace(width: 0.102, height: 0.095, y: -0.035)
        case .busy: GrokBallFace(width: 0.115, height: 0.082, y: 0.020)
        case .done: GrokBallFace(width: 0.145, height: 0.045, y: -0.015)
        case .error: GrokBallFace(width: 0.110, height: 0.145, y: 0.025)
        case .waiting: GrokBallFace(width: 0.100, height: 0.135, y: -0.012)
        case .loading: GrokBallFace(width: 0.128, height: 0.155, y: 0.000)
        case .searching: GrokBallFace(width: 0.085, height: 0.165, y: -0.020)
        }
    }

    public static func lerp(_ a: GrokBallFace, _ b: GrokBallFace, t: Double) -> GrokBallFace {
        let clamped = t.isFinite ? min(1, max(0, t)) : 1
        return GrokBallFace(
            width: a.width + (b.width - a.width) * clamped,
            height: a.height + (b.height - a.height) * clamped,
            y: a.y + (b.y - a.y) * clamped
        )
    }

    /// Generates `points` (default 48) perimeter coordinates for one horizontal stadium eye.
    public static func eyePoints(
        for face: GrokBallFace,
        centerX: Double,
        points: Int = 48,
        verticalSquash: Double = 1.0
    ) -> [(x: Double, y: Double)] {
        let count = max(8, points)
        let effectiveHeight = max(0.008, face.height * verticalSquash)
        let radius = min(face.width, effectiveHeight) / 2.0
        let horizontal = max(0.0, face.width / 2.0 - radius)
        let vertical = max(0.0, effectiveHeight / 2.0 - radius)
        var out: [(x: Double, y: Double)] = []
        out.reserveCapacity(count)
        for i in 0..<count {
            let angle = 2.0 * Double.pi * Double(i) / Double(count)
            let cx = cos(angle)
            let sy = sin(angle)
            let x = centerX + radius * cx + (cx >= 0 ? horizontal : -horizontal)
            let y = face.y + radius * sy + (sy >= 0 ? vertical : -vertical)
            out.append((x: x, y: y))
        }
        return out
    }
}

/// Critically-damped spin oscillator and spherical surface eye projection (`AiBallSpin`).
public enum GrokBallSpin {
    public static let frequency: Double = 6.2
    public static let turn: Double = 2.0 * Double.pi
    public static let maxSeconds: Double = 2.4
    public static let ribbonCount: Int = 2

    public struct Spring: Sendable, Equatable {
        public var angle: Double
        public var velocity: Double

        public init(angle: Double = 0.0, velocity: Double = 0.0) {
            self.angle = angle
            self.velocity = velocity
        }

        public var settled: Bool {
            abs(GrokBallSpin.turn - angle) < 0.01 && abs(velocity) < 0.05
        }
    }

    public struct EyeProjection: Sendable, Equatable {
        public let centerX: Double
        public let scaleX: Double
        public let visible: Bool

        public init(centerX: Double, scaleX: Double, visible: Bool) {
            self.centerX = centerX
            self.scaleX = scaleX
            self.visible = visible
        }
    }

    public static func step(_ spring: Spring, elapsed: Double) -> Spring {
        guard elapsed.isFinite, elapsed > 0.0 else { return spring }
        let dt = min(elapsed, 0.05)
        let steps = max(1, Int(ceil(dt * 120.0)))
        let h = dt / Double(steps)
        var x = spring.angle
        var v = spring.velocity
        for _ in 0..<steps {
            v += (frequency * frequency * (turn - x) - 2.0 * frequency * v) * h
            x += v * h
        }
        return Spring(angle: x, velocity: v)
    }

    public static func project(centerX: Double, centerY: Double, yaw: Double) -> EyeProjection {
        guard centerX.isFinite, centerY.isFinite, yaw.isFinite else {
            return EyeProjection(centerX: 0, scaleX: 0, visible: false)
        }
        let halfWidth = sqrt(max(0.01, 0.25 - centerY * centerY))
        let ratio = min(0.92, max(-0.92, centerX / halfWidth))
        let theta = asin(ratio)
        let cosine = cos(theta + yaw)
        let scaleX = min(2.6, max(0.0, cosine / cos(theta)))
        return EyeProjection(
            centerX: halfWidth * sin(theta + yaw),
            scaleX: scaleX,
            visible: cosine > 0.02
        )
    }

    public static func smooth(current: Double, target: Double, dt: Double) -> Double {
        let clamped = dt.isFinite ? min(0.05, max(0.0, dt)) : 0.0
        let k = 1.0 - exp(-5.66 * clamped)
        return current + (target - current) * k
    }

    public static func ribbonAlpha(seconds: Double, velocity: Double) -> Double {
        guard seconds.isFinite, velocity.isFinite,
              seconds >= 0.0, seconds <= 1.6, abs(velocity) >= 0.9 else { return 0.0 }
        return min(1.6 - seconds, 0.35) / 0.35 * 0.42
    }
}

/// Asymmetric hero parallax from Android `HomeHeroFeedback.kt` (clamped ±1.0pt).
public struct HomeHeroParallax: Sendable, Equatable {
    public let dateX: Double
    public let dateY: Double
    public let cardX: Double
    public let cardY: Double
    public let contactLiftY: Double

    public static let zero = HomeHeroParallax(dateX: 0, dateY: 0, cardX: 0, cardY: 0, contactLiftY: 0)

    public init(dateX: Double, dateY: Double, cardX: Double, cardY: Double, contactLiftY: Double) {
        self.dateX = dateX
        self.dateY = dateY
        self.cardX = cardX
        self.cardY = cardY
        self.contactLiftY = contactLiftY
    }

    public static func from(offsetX: Double, offsetY: Double, contact: Bool) -> HomeHeroParallax {
        func clamp1(_ v: Double) -> Double { v.isFinite ? min(1.0, max(-1.0, v)) : 0.0 }
        return HomeHeroParallax(
            dateX: clamp1(-0.08 * offsetX),
            dateY: clamp1(0.03 * offsetY),
            cardX: clamp1(0.08 * offsetX),
            cardY: clamp1(-0.04 * offsetY),
            contactLiftY: contact ? -1.5 : 0.0
        )
    }
}

/// Ceramic body constants matching Android `AiBallGlyphs.kt` verbatim.
public enum GrokBallPalette {
    public static let eyeHex: UInt32 = 0x111516
    public static let bodyStops: [(location: Double, hex: UInt32)] = [
        (0.00, 0xF6F3EE),
        (0.62, 0xF3F0E9),
        (1.00, 0xD6D3CD)
    ]
    public static let gradientCenterX: Double = 0.38
    public static let gradientCenterY: Double = 0.32
    public static let gradientRadius: Double = 0.75
}
