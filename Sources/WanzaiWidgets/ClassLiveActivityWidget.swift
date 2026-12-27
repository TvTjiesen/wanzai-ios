import ActivityKit
import SwiftUI
import WidgetKit
import WanzaiCore

struct ClassLiveActivityWidget: Widget {
    private let teal = Color(red: 0x2E / 255.0, green: 0x6B / 255.0, blue: 0x64 / 255.0)

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ClassActivityAttributes.self) { context in
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(context.state.courseName)
                        .font(.headline)
                        .lineLimit(1)
                    Text("\(context.state.timeLabel) · \(context.state.room)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text(context.state.statusText)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(teal)
                    Text(context.state.sectionLabel)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(14)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.state.sectionLabel, systemImage: "graduationcap.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(teal)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.state.statusText)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(teal)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(context.state.courseName) · \(context.state.room)")
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                        ProgressView(value: context.state.progress)
                            .tint(teal)
                    }
                }
            } compactLeading: {
                Image(systemName: "graduationcap.fill")
                    .foregroundStyle(teal)
            } compactTrailing: {
                Text(context.state.sectionLabel)
                    .font(.caption2.weight(.semibold))
            } minimal: {
                Image(systemName: "graduationcap.fill")
                    .foregroundStyle(teal)
            }
        }
    }
}
