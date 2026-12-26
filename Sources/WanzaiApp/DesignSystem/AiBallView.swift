import SwiftUI
import UIKit
import WanzaiCore

public struct AiBallView: View {
    public let observation: HomeBallObservation
    public var diameter: CGFloat
    public var statusSummary: String
    public var onParallaxOffset: ((CGSize) -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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

    public var body: some View {
        ZStack {
            Canvas { context, size in
                let rect = CGRect(origin: .zero, size: size)
                let sphere = Path(ellipseIn: rect.insetBy(dx: 1, dy: 1))
                context.fill(sphere, with: .radialGradient(Gradient(colors: [Color(hex: 0x48535A), Color(hex: 0x20282D), Color(hex: 0x101619)]), center: CGPoint(x: size.width * 0.32, y: size.height * 0.25), startRadius: 1, endRadius: size.width * 0.85))
                context.stroke(sphere, with: .color(tint.opacity(observation.phase == .ready ? 0.52 : 0.28)), lineWidth: 1.2)
                let shine = Path(ellipseIn: CGRect(x: size.width * 0.20, y: size.height * 0.12, width: size.width * 0.35, height: size.height * 0.18))
                context.fill(shine, with: .linearGradient(Gradient(colors: [.white.opacity(0.24), .white.opacity(0)]), startPoint: CGPoint(x: size.width * 0.36, y: size.height * 0.12), endPoint: CGPoint(x: size.width * 0.36, y: size.height * 0.3)))
                let eyeY = size.height * 0.48 + gaze.height
                let eyeShift = gaze.width
                let eyeColor = Color(hex: 0xE5ECEB).opacity(0.92)
                if observation.phase == .unknown {
                    for x in [size.width * 0.39, size.width * 0.5, size.width * 0.61] {
                        let dot = Path(ellipseIn: CGRect(x: x - 1.5 + eyeShift, y: eyeY - 1.5, width: 3, height: 3)); context.fill(dot, with: .color(eyeColor.opacity(0.75)))
                    }
                } else {
                    for x in [size.width * 0.37 + eyeShift, size.width * 0.63 + eyeShift] {
                        let eyeRect = CGRect(x: x - size.width * 0.055, y: eyeY - size.height * 0.035, width: size.width * 0.11, height: size.height * (observation.phase == .reading ? 0.055 : 0.085))
                        var eye = Path(ellipseIn: eyeRect)
                        if observation.phase == .error { eye = Path(); eye.move(to: CGPoint(x: eyeRect.minX, y: eyeRect.maxY)); eye.addLine(to: CGPoint(x: eyeRect.maxX, y: eyeRect.minY)) }
                        context.stroke(eye, with: .color(eyeColor), style: StrokeStyle(lineWidth: max(1.4, size.width * 0.035), lineCap: .round))
                    }
                }
                if observation.phase == .error {
                    for x in [size.width * 0.37 + eyeShift, size.width * 0.63 + eyeShift] {
                        var brow = Path(); brow.move(to: CGPoint(x: x - size.width * 0.075, y: eyeY - size.height * 0.10)); brow.addLine(to: CGPoint(x: x + size.width * 0.055, y: eyeY - size.height * 0.13))
                        context.stroke(brow, with: .color(tint.opacity(0.75)), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
                    }
                }
            }
            if showingStatus {
                VStack(alignment: .leading, spacing: 5) {
                    Text(observation.phase.displayTitle).font(.caption.weight(.semibold))
                    Text(statusSummary).font(.caption2).lineLimit(3)
                }.padding(11).frame(maxWidth: 190, alignment: .leading).glassEffect(.regular, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .offset(y: -diameter * 0.95).transition(.scale(scale: 0.92).combined(with: .opacity)).zIndex(1)
            }
        }
        .frame(width: diameter, height: diameter)
        .rotation3DEffect(.degrees(spin), axis: (x: 0, y: 1, z: 0))
        .offset(dragOffset)
        .contentShape(Circle())
        .gesture(dragGesture)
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
        .onLongPressGesture(minimumDuration: 0.5, perform: showStatus)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("首页状态球")
        .accessibilityValue("\(observation.phase.displayTitle)，\(statusSummary)")
        .accessibilityHint("点按互动，双击旋转，拖动回弹，长按查看真实状态")
        .onDisappear { recenterTask?.cancel(); dismissTask?.cancel(); onParallaxOffset?(.zero) }
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 2).onChanged { value in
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
