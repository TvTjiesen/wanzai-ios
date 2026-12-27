import SwiftUI
import WanzaiCore

public struct WanzaiGlassCard<Content: View>: View {
    private let cornerRadius: CGFloat
    private let padding: CGFloat
    private let interactive: Bool
    private let content: Content
    public init(cornerRadius: CGFloat = 24, padding: CGFloat = 16, interactive: Bool = false, @ViewBuilder content: () -> Content) {
        self.cornerRadius = cornerRadius; self.padding = padding; self.interactive = interactive; self.content = content()
    }
    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .padding(padding)
            .glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
            .overlay {
                shape.strokeBorder(.white.opacity(0.24), lineWidth: 0.7)
                    .allowsHitTesting(false)
            }
    }
}

public struct FocusGlassCardContainer<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    private let cornerRadius: CGFloat
    private let isFetching: Bool
    private let isError: Bool
    private let backingColor: Color?
    private let content: Content

    public init(cornerRadius: CGFloat = 38, isFetching: Bool = false, isError: Bool = false, backingColor: Color? = nil, @ViewBuilder content: () -> Content) {
        self.cornerRadius = cornerRadius
        self.isFetching = isFetching
        self.isError = isError
        self.backingColor = backingColor
        self.content = content()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let rimTint: Color = isError ? Color(hex: 0xD47D73) : WanzaiBrand.qingdaiTeal
        let fallbackBacking: Color = backingColor ?? (colorScheme == .dark ? Color(hex: 0x1D2224) : Color(hex: 0xFBFCFE))
        content
            .background(fallbackBacking.opacity(colorScheme == .dark ? 0.56 : 0.74), in: shape)
            .glassEffect(.regular, in: shape)
            .overlay {
                shape.strokeBorder(.white.opacity(colorScheme == .dark ? 0.18 : 0.42), lineWidth: 0.8)
                    .allowsHitTesting(false)
            }
            .overlay {
                if isFetching || isError {
                    shape.strokeBorder(rimTint.opacity(colorScheme == .dark ? 0.82 : 0.72), lineWidth: 1.5)
                        .allowsHitTesting(false)
                }
            }
    }
}

public struct WanzaiGlassChip<Content: View>: View {
    private let interactive: Bool
    private let content: Content
    public init(interactive: Bool = true, @ViewBuilder content: () -> Content) { self.interactive = interactive; self.content = content() }
    public var body: some View { content.padding(.horizontal, 12).padding(.vertical, 7).glassEffect(interactive ? .regular.interactive() : .regular, in: Capsule()) }
}

public struct WanzaiFloatingActionCircle: View {
    public let systemImage: String
    public let accessibilityLabel: String
    private let action: () -> Void
    public init(systemImage: String, accessibilityLabel: String, action: @escaping () -> Void) { self.systemImage = systemImage; self.accessibilityLabel = accessibilityLabel; self.action = action }
    public var body: some View {
        Button { WanzaiHaptics.tap(); action() } label: {
            Image(systemName: systemImage).font(.system(size: 17, weight: .semibold)).frame(width: 44, height: 44)
                .glassEffect(.regular.interactive(), in: Circle())
        }.buttonStyle(WanzaiPressScaleButtonStyle()).accessibilityLabel(accessibilityLabel)
    }
}

public struct WanzaiGlassGroup<Content: View>: View {
    private let spacing: CGFloat; private let content: Content
    public init(spacing: CGFloat = 12, @ViewBuilder content: () -> Content) { self.spacing = spacing; self.content = content() }
    public var body: some View { GlassEffectContainer(spacing: spacing) { content } }
}

public struct WanzaiSecondaryContainer<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    private let preset: BackgroundPresetID; private let content: Content
    public init(preset: BackgroundPresetID, @ViewBuilder content: () -> Content) { self.preset = preset; self.content = content() }
    public var body: some View {
        content.frame(maxWidth: .infinity, maxHeight: .infinity).background(WanzaiBackgroundPalette.palette(for: preset).paper(for: colorScheme).ignoresSafeArea())
    }
}

public struct WanzaiStatusBadge: View {
    public let text: String; public let tint: Color
    public init(text: String, tint: Color) { self.text = text; self.tint = tint }
    public var body: some View { Text(text).font(.caption.weight(.medium)).foregroundStyle(tint).padding(.horizontal, 9).padding(.vertical, 5).background(tint.opacity(0.10), in: Capsule()) }
}
