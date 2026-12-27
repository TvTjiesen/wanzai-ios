import SwiftUI
import UIKit
import WanzaiCore

public struct AiBallView: View {
    public let observation: HomeBallObservation
    public var diameter: CGFloat
    public var statusSummary: String
    public var onParallaxOffset: ((CGSize) -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var gaze = CGSize.zero
    @State private var dragOffset = CGSize.zero
    @State private var spin: Double = 0
    @State private var showingStatus = false
    @State private var recenterTask: Task<Void, Never>?
    @State private var dismissTask: Task<Void, Never>?

    public init(observation: HomeBallObservation, diameter: CGFloat = 56, statusSummary: String, onParallaxOffset: ((CGSize) -> Void)? = nil) {
        self.observation = observation; self.diameter = diameter; self.statusSummary = statusSummary; self.onParallaxOffset = onParallaxOffset
    }

    private var tint: Color {
        switch observation.phase {
        case .ready: return WanzaiBrand.qingdaiTeal
        case .reading: return Color(hex: 0x8BC7D9)
        case .waiting: return Color(hex: 0xD8AE68)
        case .unknown: return Color(hex: 0x899195)
        case .error: return Color(hex: 0xD47D73)
        }
    }

    private var face: (width: CGFloat, height: CGFloat, y: CGFloat) {
        switch observation.phase {
        case .ready: return (0.095, 0.125, 0)
        case .reading: return (0.118, 0.155, -0.015)
        case .waiting: return (0.100, 0.135, -0.012)
        case .unknown: return (0.145, 0.022, 0.030)
        case .error: return (0.110, 0.135, 0.020)
        }
    }

    public var body: some View {
        ZStack {
            if colorScheme == .dark || observation.phase == .reading || observation.phase == .waiting || observation.phase == .error {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [tint.opacity(0.22), tint.opacity(0.0)],
                            center: .center,
                            startRadius: diameter * 0.38,
                            endRadius: diameter * (diameter <= 40 ? 0.59 : 0.68)
                        )
                    )
                    .frame(width: diameter * (diameter <= 40 ? 1.18 : 1.36), height: diameter * (diameter <= 40 ? 1.18 : 1.36))
                    .allowsHitTesting(false)
            }
            Circle()
                .fill(Color(hex: 0xD6D3CD))
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.38 : 0.14), radius: diameter * 0.16, x: 0, y: diameter * 0.10)
            Canvas { context, size in
                let rect = CGRect(origin: .zero, size: size)
                let sphere = Path(ellipseIn: rect.insetBy(dx: 1, dy: 1))
                let stops: [Gradient.Stop] = [
                    .init(color: Color(hex: 0xF6F3EE), location: 0),
                    .init(color: Color(hex: 0xF3F0E9), location: 0.62),
                    .init(color: Color(hex: 0xD6D3CD), location: 1)
                ]
                context.fill(sphere, with: .radialGradient(Gradient(stops: stops), center: CGPoint(x: size.width * 0.38, y: size.height * 0.32), startRadius: 0, endRadius: size.width * 0.75))
                context.stroke(sphere, with: .color(.white.opacity(0.55)), lineWidth: max(0.7, size.width * 0.012))
                let eyeY = size.height * (0.5 + face.y) + gaze.height
                let eyeShift = gaze.width
                let eyeColor = Color(hex: 0x111516)
                for centerX in [-CGFloat(0.145), CGFloat(0.145)] {
                    let width = size.width * face.width
                    let height = max(size.height * face.height, size.height * 0.022)
                    let eyeRect = CGRect(x: size.width * (0.5 + centerX) + eyeShift - width / 2, y: eyeY - height / 2, width: width, height: height)
                    let eye = Path(roundedRect: eyeRect, cornerRadius: height / 2)
                    if observation.phase == .error {
                        var tilted = context
                        tilted.translateBy(x: eyeRect.midX, y: eyeRect.midY)
                        tilted.rotate(by: .degrees(centerX < 0 ? -10 : 10))
                        tilted.translateBy(x: -eyeRect.midX, y: -eyeRect.midY)
                        tilted.fill(eye, with: .color(eyeColor))
                    } else {
                        context.fill(eye, with: .color(eyeColor))
                    }
                }
                if observation.phase == .error {
                    let marker = Path(ellipseIn: CGRect(x: size.width * 0.76, y: size.height * 0.72, width: size.width * 0.07, height: size.height * 0.07))
                    context.fill(marker, with: .color(Color(hex: 0xD47D73).opacity(0.8)))
                }
            }
        }
        .frame(width: diameter, height: diameter)
        .rotation3DEffect(.degrees(spin), axis: (x: 0, y: 1, z: 0))
        .offset(dragOffset)
        .contentShape(Circle())
        .popover(isPresented: $showingStatus, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 6) {
                Text(observation.phase.displayTitle)
                    .font(.subheadline.weight(.semibold))
                Text(statusSummary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .frame(maxWidth: 230, alignment: .leading)
            .presentationCompactAdaptation(.popover)
        }
        .onLongPressGesture(minimumDuration: 0.45, maximumDistance: 12, perform: showStatus)
        .simultaneousGesture(TapGesture(count: 2).onEnded { doubleTap() })
        .simultaneousGesture(
            SpatialTapGesture(count: 1).onEnded { event in
                if showingStatus {
                    hideStatus()
                } else {
                    singleTap(at: event.location)
                }
            }
        )
        .gesture(dragGesture)
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("ai-ball-orb")
        .accessibilityLabel("首页状态球")
        .accessibilityValue("\(observation.phase.displayTitle)，\(statusSummary)")
        .accessibilityHint("点按互动，双击旋转，拖动回弹，长按查看真实状态")
        .onDisappear { recenterTask?.cancel(); dismissTask?.cancel(); onParallaxOffset?(.zero) }
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 10).onChanged { value in
            var offset = value.translation
            let distance = hypot(offset.width, offset.height)
            if distance > 12 { let factor = 12 / distance; offset = CGSize(width: offset.width * factor, height: offset.height * factor) }
            dragOffset = offset
            onParallaxOffset?(CGSize(width: -offset.width * 0.25, height: -offset.height * 0.25))
        }.onEnded { _ in
            withAnimation(reduceMotion ? nil : WanzaiMotion.springReturn) {
                dragOffset = .zero
                onParallaxOffset?(.zero)
            }
        }
    }

    private func singleTap(at location: CGPoint) {
        WanzaiHaptics.tap(); recenterTask?.cancel()
        let center = diameter / 2
        let dx = max(-4.5, min(4.5, (location.x - center) * 0.16))
        let dy = max(-3.5, min(3.5, (location.y - center) * 0.16))
        withAnimation(reduceMotion ? nil : WanzaiMotion.springSettle) {
            gaze = CGSize(width: dx, height: dy)
        }
        recenterTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.1))
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : WanzaiMotion.springSettle) { gaze = .zero }
        }
    }

    private func doubleTap() {
        WanzaiHaptics.select()
        guard !reduceMotion else { return }
        withAnimation(WanzaiMotion.springSettle) { spin += 360 }
    }

    private func showStatus() {
        WanzaiHaptics.select(); dismissTask?.cancel()
        withAnimation(reduceMotion ? nil : WanzaiMotion.springSettle) { showingStatus = true }
        dismissTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(3.2))
            guard !Task.isCancelled else { return }
            hideStatus()
        }
    }

    private func hideStatus() {
        dismissTask?.cancel()
        withAnimation(reduceMotion ? nil : WanzaiMotion.springSettle) { showingStatus = false }
    }
}
