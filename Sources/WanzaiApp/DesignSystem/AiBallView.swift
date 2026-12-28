import SwiftUI
import UIKit
import WanzaiCore

/// Native SwiftUI renderer for the 1:1 `GrokBallEngine` (`tycoding/grok-ball` MIT port).
/// Renders a warm ceramic sphere, 48-point strictly parallel horizontal stadium eyes,
/// critically-damped spherical spin with limb culling & velocity-coupled orbital ribbons,
/// autonomous blinking, and asymmetric hero parallax.
public struct AiBallView: View {
    public let observation: HomeBallObservation
    public var diameter: CGFloat
    public var statusSummary: String
    public var onParallaxOffset: ((CGSize) -> Void)?
    public var onHeroParallax: ((HomeHeroParallax) -> Void)?
    public var grokStateOverride: GrokBallState?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    @State private var gazeX: Double = 0
    @State private var gazeY: Double = 0
    @State private var targetGazeX: Double = 0
    @State private var targetGazeY: Double = 0
    @State private var dragOffset: CGSize = .zero
    @State private var isPressing = false
    @State private var showingStatus = false

    @State private var spinSpring = GrokBallSpin.Spring(angle: GrokBallSpin.turn, velocity: 0)
    @State private var spinStartDate: Date?
    @State private var lastTickDate: Date = .now
    @State private var arrivalStartDate: Date = .now
    @State private var nextBlinkDate: Date = Date().addingTimeInterval(2.6)
    @State private var blinkStartDate: Date?

    @State private var recenterTask: Task<Void, Never>?
    @State private var dismissTask: Task<Void, Never>?

    public init(
        observation: HomeBallObservation,
        diameter: CGFloat = 56,
        statusSummary: String,
        onParallaxOffset: ((CGSize) -> Void)? = nil,
        onHeroParallax: ((HomeHeroParallax) -> Void)? = nil,
        grokStateOverride: GrokBallState? = nil
    ) {
        self.observation = observation
        self.diameter = diameter
        self.statusSummary = statusSummary
        self.onParallaxOffset = onParallaxOffset
        self.onHeroParallax = onHeroParallax
        self.grokStateOverride = grokStateOverride
    }

    private var activeState: GrokBallState {
        if let grokStateOverride { return grokStateOverride }
        if !reduceMotion, Date().timeIntervalSince(arrivalStartDate) < 1.6, observation.phase == .ready {
            return .curious
        }
        return GrokBallState.from(phase: observation.phase)
    }

    private var statusTint: Color {
        switch observation.phase {
        case .ready: WanzaiBrand.indigo
        case .reading: Color(hex: 0x5A8FD8)
        case .waiting: WanzaiBrand.warn
        case .unknown: WanzaiBrand.quiet
        case .error: Color(hex: 0xD14A2E)
        }
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: reduceMotion && !isSpinning)) { timeline in
            let now = timeline.date
            let blinkSquash = computeBlinkSquash(at: now)
            let spinElapsed = spinStartDate.map { now.timeIntervalSince($0) } ?? -1
            let currentYaw = isSpinning ? spinSpring.angle : 0.0
            let ribbonAlpha = isSpinning ? GrokBallSpin.ribbonAlpha(seconds: spinElapsed, velocity: spinSpring.velocity) : 0.0
            let face = GrokBallFace.of(activeState)

            ZStack {
                if colorScheme == .dark || observation.phase == .reading || observation.phase == .waiting || observation.phase == .error {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [statusTint.opacity(colorScheme == .dark ? 0.24 : 0.14), .clear],
                                center: .center,
                                startRadius: diameter * 0.40,
                                endRadius: diameter * (diameter <= 40 ? 0.58 : 0.66)
                            )
                        )
                        .frame(width: diameter * (diameter <= 40 ? 1.16 : 1.32), height: diameter * (diameter <= 40 ? 1.16 : 1.32))
                        .allowsHitTesting(false)
                }

                // Warm ceramic 3D sphere matching Android `AiBallGlyphs.kt` verbatim.
                Circle()
                    .fill(Color(hex: 0xD6D3CD))
                    .shadow(
                        color: .black.opacity(colorScheme == .dark ? 0.36 : 0.14),
                        radius: diameter * (isPressing ? 0.18 : 0.13),
                        x: 0,
                        y: diameter * (isPressing ? 0.12 : 0.08)
                    )

                Canvas { context, size in
                    let rect = CGRect(origin: .zero, size: size)
                    let sphere = Path(ellipseIn: rect.insetBy(dx: 0.7, dy: 0.7))

                    let stops = GrokBallPalette.bodyStops.map { stop in
                        Gradient.Stop(color: Color(hex: stop.hex), location: CGFloat(stop.location))
                    }
                    context.fill(
                        sphere,
                        with: .radialGradient(
                            Gradient(stops: stops),
                            center: CGPoint(
                                x: size.width * CGFloat(GrokBallPalette.gradientCenterX),
                                y: size.height * CGFloat(GrokBallPalette.gradientCenterY)
                            ),
                            startRadius: 0,
                            endRadius: size.width * CGFloat(GrokBallPalette.gradientRadius)
                        )
                    )
                    context.stroke(sphere, with: .color(.white.opacity(0.62)), lineWidth: max(0.7, size.width * 0.012))

                    // Velocity-coupled orbital ribbons during spherical spin.
                    if ribbonAlpha > 0.01 {
                        for idx in 0..<GrokBallSpin.ribbonCount {
                            let angle = currentYaw * 1.35 + Double(idx) * Double.pi
                            let rx = size.width * 0.44
                            let ry = size.height * 0.16
                            var ribbon = Path()
                            ribbon.addEllipse(in: CGRect(x: size.width / 2 - rx, y: size.height / 2 - ry, width: rx * 2, height: ry * 2))
                            var rCtx = context
                            rCtx.translateBy(x: size.width / 2, y: size.height / 2)
                            rCtx.rotate(by: .radians(angle * 0.35 + (idx == 0 ? 0.25 : -0.25)))
                            rCtx.translateBy(x: -size.width / 2, y: -size.height / 2)
                            rCtx.stroke(
                                ribbon,
                                with: .color(statusTint.opacity(ribbonAlpha)),
                                style: StrokeStyle(lineWidth: max(1.2, size.width * 0.025), lineCap: .round, dash: [size.width * 0.42, size.width * 0.58])
                            )
                        }
                    }

                    // 48-point strictly parallel horizontal stadium eyes with spherical projection.
                    let eyeColor = Color(hex: GrokBallPalette.eyeHex)
                    let baseGazeX = gazeX * 0.055
                    let baseGazeY = gazeY * 0.045
                    let centerPositions: [Double] = [-GrokBallFace.eyeCenterX, GrokBallFace.eyeCenterX]

                    for rawCX in centerPositions {
                        let projected = GrokBallSpin.project(
                            centerX: rawCX + baseGazeX,
                            centerY: face.y + baseGazeY,
                            yaw: currentYaw
                        )
                        guard projected.visible else { continue }

                        let pts = GrokBallFace.eyePoints(
                            for: face,
                            centerX: 0.0,
                            points: GrokBallFace.defaultPointCount,
                            verticalSquash: blinkSquash
                        )
                        guard let first = pts.first else { continue }

                        var path = Path()
                        let cxPx = size.width * CGFloat(0.5 + projected.centerX)
                        let cyPx = size.height * CGFloat(0.5 + baseGazeY)
                        let sx = CGFloat(projected.scaleX)

                        path.move(to: CGPoint(x: cxPx + size.width * CGFloat(first.x) * sx, y: cyPx + size.height * CGFloat(first.y)))
                        for pt in pts.dropFirst() {
                            path.addLine(to: CGPoint(x: cxPx + size.width * CGFloat(pt.x) * sx, y: cyPx + size.height * CGFloat(pt.y)))
                        }
                        path.closeSubpath()
                        context.fill(path, with: .color(eyeColor))
                    }

                    // Subtle rim indicator dot for non-ready states (no tilted eyes!).
                    if observation.phase == .error || observation.phase == .waiting {
                        let r = size.width * 0.048
                        let dot = Path(ellipseIn: CGRect(x: size.width * 0.77 - r, y: size.height * 0.77 - r, width: r * 2, height: r * 2))
                        context.fill(dot, with: .color(statusTint))
                        context.stroke(dot, with: .color(.white.opacity(0.9)), lineWidth: max(0.8, size.width * 0.015))
                    }
                }
            }
            .onChange(of: now) { _, tick in
                stepPhysics(at: tick)
            }
        }
        .frame(width: diameter, height: diameter)
        .scaleEffect(isPressing && !reduceMotion ? 1.04 : 1.0)
        .offset(dragOffset)
        .contentShape(Circle())
        .popover(isPresented: $showingStatus, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Circle().fill(statusTint).frame(width: 7, height: 7)
                    Text("\(observation.phase.displayTitle) · \(activeState.displayTitle)")
                        .font(.subheadline.weight(.semibold))
                }
                Text(statusSummary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .frame(maxWidth: 236, alignment: .leading)
            .presentationCompactAdaptation(.popover)
        }
        .onLongPressGesture(minimumDuration: 0.45, maximumDistance: 12, perform: showStatus)
        .simultaneousGesture(TapGesture(count: 2).onEnded { triggerSpin() })
        .simultaneousGesture(
            SpatialTapGesture(count: 1).onEnded { event in
                if showingStatus {
                    hideStatus()
                } else {
                    lookAt(event.location)
                }
            }
        )
        .gesture(dragGesture)
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("ai-ball-orb")
        .accessibilityLabel("首页状态球")
        .accessibilityValue("\(observation.phase.displayTitle)，\(statusSummary)")
        .accessibilityHint("点按看向触点，双击球面旋转，拖动回弹视差，长按查看真实状态")
        .onAppear {
            arrivalStartDate = .now
            lastTickDate = .now
            nextBlinkDate = Date().addingTimeInterval(2.4)
        }
        .onDisappear {
            recenterTask?.cancel()
            dismissTask?.cancel()
            onParallaxOffset?(.zero)
            onHeroParallax?(.zero)
        }
    }

    private var isSpinning: Bool {
        spinStartDate != nil && !spinSpring.settled
    }

    private func computeBlinkSquash(at now: Date) -> Double {
        guard !reduceMotion, let start = blinkStartDate else { return 1.0 }
        let t = now.timeIntervalSince(start)
        // 70ms close -> 110ms open, 82% squash (matching Android AiBall.kt).
        if t < 0 { return 1.0 }
        if t < 0.07 { return 1.0 - 0.82 * (t / 0.07) }
        if t < 0.18 { return 0.18 + 0.82 * ((t - 0.07) / 0.11) }
        return 1.0
    }

    private func stepPhysics(at now: Date) {
        let dt = min(0.05, max(0.0, now.timeIntervalSince(lastTickDate)))
        lastTickDate = now
        guard dt > 0 else { return }

        gazeX = GrokBallSpin.smooth(current: gazeX, target: targetGazeX, dt: dt)
        gazeY = GrokBallSpin.smooth(current: gazeY, target: targetGazeY, dt: dt)

        if let start = spinStartDate {
            let next = GrokBallSpin.step(spinSpring, elapsed: dt)
            spinSpring = next
            if next.settled || now.timeIntervalSince(start) > GrokBallSpin.maxSeconds {
                spinStartDate = nil
                spinSpring = GrokBallSpin.Spring(angle: GrokBallSpin.turn, velocity: 0)
            }
        }

        if !reduceMotion && !isSpinning {
            if let bStart = blinkStartDate, now.timeIntervalSince(bStart) > 0.22 {
                blinkStartDate = nil
                let gap: TimeInterval = (observation.phase == .reading) ? 1.8 : 3.4
                nextBlinkDate = now.addingTimeInterval(gap + Double.random(in: -0.4...0.9))
            } else if blinkStartDate == nil && now >= nextBlinkDate && activeState != .sleep {
                blinkStartDate = now
            }
        }
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                isPressing = true
                var offset = value.translation
                let dist = hypot(offset.width, offset.height)
                if dist > 12 {
                    let factor = 12 / dist
                    offset = CGSize(width: offset.width * factor, height: offset.height * factor)
                }
                dragOffset = offset
                targetGazeX = Double(offset.width / 12.0)
                targetGazeY = Double(offset.height / 12.0)
                let hero = HomeHeroParallax.from(offsetX: Double(offset.width), offsetY: Double(offset.height), contact: true)
                onHeroParallax?(hero)
                onParallaxOffset?(CGSize(width: hero.dateX, height: hero.dateY))
            }
            .onEnded { _ in
                isPressing = false
                targetGazeX = 0
                targetGazeY = 0
                withAnimation(reduceMotion ? nil : WanzaiMotion.springReturn) {
                    dragOffset = .zero
                }
                onHeroParallax?(.zero)
                onParallaxOffset?(.zero)
            }
    }

    private func lookAt(_ location: CGPoint) {
        WanzaiHaptics.tap()
        recenterTask?.cancel()
        let center = diameter / 2
        targetGazeX = min(1, max(-1, Double((location.x - center) / max(1, center))))
        targetGazeY = min(1, max(-1, Double((location.y - center) / max(1, center))))
        recenterTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.2))
            guard !Task.isCancelled else { return }
            targetGazeX = 0
            targetGazeY = 0
        }
    }

    private func triggerSpin() {
        WanzaiHaptics.select()
        guard !reduceMotion else { return }
        spinSpring = GrokBallSpin.Spring(angle: 0, velocity: 0)
        spinStartDate = .now
        lastTickDate = .now
    }

    private func showStatus() {
        WanzaiHaptics.select()
        dismissTask?.cancel()
        withAnimation(reduceMotion ? nil : WanzaiMotion.springSettle) { showingStatus = true }
        dismissTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(3.5))
            guard !Task.isCancelled else { return }
            hideStatus()
        }
    }

    private func hideStatus() {
        dismissTask?.cancel()
        withAnimation(reduceMotion ? nil : WanzaiMotion.springSettle) { showingStatus = false }
    }
}
