import SwiftUI
import WanzaiCore

/// Android-parity Home section:
/// - Fixed floating header (`柒合院` + refresh + week pill + search) with scroll-driven veil blur
/// - Dynamic pull-stretch & dual-layer pull-blur sky + 26pt date & weekday
/// - 96pt real GrokBall perched astride the 38pt FocusGlassCard (Glass surface #1)
/// - Compact 52pt QuickActions with bare monochrome icons (Glass surface #2)
/// - Solid elevated paper cards below (zero milky glass overuse!):
///   Rollcall section, Top-3 Todos card, auto-hiding continuous-rail Today Timeline, Campus Run card.
struct HomeSectionView: View {
    @Environment(AppGraph.self) private var graph
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(WanzaiPrefsKeys.skyPreset) private var skyPresetRaw: String = SkyPresetID.auto.rawValue
    let zoomNamespace: Namespace.ID

    @State private var heroParallax: HomeHeroParallax = .zero
    @State private var scrollOffsetY: CGFloat = 0

    private var activeSkyPreset: SkyPresetID { SkyPresetID(rawValue: skyPresetRaw) ?? .auto }
    private var skyLook: SkyLook { SkyLook.of(activeSkyPreset) }
    private var palette: WanzaiBackgroundPalette { WanzaiBackgroundPalette.palette(for: graph.theme.backgroundPresetID) }
    private var paperColor: Color { palette.paper(for: colorScheme) }
    private var cardSurface: Color { palette.cardSurface(for: colorScheme) }
    private var weekInfo: (week: Int, isManual: Bool) { graph.effectiveTeachingWeek }
    private var todaySlots: [ScheduleSlot] { graph.todaySlots() }

    /// Pull-to-stretch extra sky height matching Android `PULL_SKY_GAIN = 1.25f`.
    private var pullExtra: CGFloat {
        guard scrollOffsetY < 0 else { return 0 }
        return min(180, (-scrollOffsetY) * 1.25)
    }

    /// 0 -> 1 header blur progress after scrolling past dead-zone.
    private var headerProgress: CGFloat {
        min(1, max(0, (scrollOffsetY - 12) / 56))
    }

    /// WCAG worst-case resolved ink for the translucent Focus card.
    private var resolvedFocusInk: SkyContrastSolver.ResolvedInk {
        let hour = Calendar.current.component(.hour, from: Date())
        let stops: [UInt32]
        switch activeSkyPreset {
        case .morning: stops = [0xA9C0DC, 0xD2DDE9, 0xF4F4F7]
        case .dusk: stops = [0x46517A, 0x98787B, 0xECA47B]
        case .night: stops = [0x0A1226, 0x18223C, 0x263252]
        case .slate: stops = [0x131F25, 0x22373C, 0x2C3A3E]
        case .aurora: stops = [0x2A1D4A, 0x6A3F9E, 0xE9B44C]
        case .blossom: stops = [0x3C2333, 0xA75B79, 0xF7E3EA]
        case .auto:
            if (5...7).contains(hour) { stops = [0x8EA7CE, 0xC2CADF, 0xF7EEF2] }
            else if (8...16).contains(hour) { stops = [0xA9CBD8, 0xC9DEE5, 0xF4F6FA] }
            else if (17...19).contains(hour) { stops = [0x4A5578, 0x997D79, 0xF0A97A] }
            else if (20...22).contains(hour) { stops = [0x1B2545, 0x2C385C, 0x3D4A72] }
            else { stops = [0x141C36, 0x1F2A4A, 0x2E3A5E] }
        }
        let tint = colorScheme == .dark ? RGBColor(hex: 0x222526) : RGBColor(hex: 0xFBFCFE)
        let alpha = colorScheme == .dark ? 0.56 : 0.74
        return SkyContrastSolver.resolveWorstCase(
            backdrops: stops.map { RGBColor(hex: $0) },
            surfaceTint: tint,
            faceAlpha: alpha
        )
    }

    var body: some View {
        ZStack(alignment: .top) {
            WanzaiPageBackground(preset: graph.theme.backgroundPresetID)

            HomeSkyView(
                preset: activeSkyPreset,
                height: 256,
                pullExtra: pullExtra,
                pageBackground: paperColor
            )
            .frame(maxWidth: .infinity, alignment: .top)
            .ignoresSafeArea(edges: .top)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    // Reserve space beneath the fixed floating header.
                    Color.clear.frame(height: 50)
                    heroAssembly
                    quickActionsGrid
                    rollcallSectionCard
                    todoSummaryCard
                    if !todaySlots.isEmpty || graph.lastErrorMessage != nil {
                        todayTimelineCard
                    }
                    campusRunCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 28)
            }
            .onScrollGeometryChange(for: CGFloat.self) { geo in
                geo.contentOffset.y + geo.contentInsets.top
            } action: { _, newValue in
                scrollOffsetY = newValue
            }
            .refreshable { await graph.refreshIfLive() }

            // Fixed single-instance floating header with scroll-driven veil blur.
            floatingHeader
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private var floatingHeader: some View {
        HStack(spacing: 8) {
            Text("柒合院")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(headerProgress > 0.35 ? Color.primary : skyLook.ink)

            Button {
                WanzaiHaptics.tap()
                Task { await graph.refreshIfLive() }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(headerProgress > 0.35 ? Color.secondary : skyLook.ink.opacity(0.85))
                    .frame(width: 28, height: 28)
                    .background((headerProgress > 0.35 ? Color.primary : skyLook.ink).opacity(0.10), in: Circle())
            }
            .buttonStyle(WanzaiPressScaleButtonStyle())
            .accessibilityLabel("刷新首页")

            Button {
                WanzaiHaptics.select()
                graph.selectedTab = .timetable
            } label: {
                Text("第\(weekInfo.week)周")
                    .font(.system(size: WanzaiType.caption, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(headerProgress > 0.35 ? WanzaiBrand.indigo : skyLook.ink)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background((headerProgress > 0.35 ? WanzaiBrand.indigo : skyLook.ink).opacity(0.12), in: Capsule())
            }
            .buttonStyle(WanzaiPressScaleButtonStyle())

            Spacer()

            WanzaiFloatingActionCircle(systemImage: "magnifyingglass", accessibilityLabel: "搜索") {
                graph.searchPresented = true
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background {
            Rectangle()
                .fill(.ultraThinMaterial)
                .opacity(headerProgress)
                .ignoresSafeArea(edges: .top)
        }
    }

    private var heroAssembly: some View {
        let focusInk = Color(hex: resolvedFocusInk.mainHex)
        let focusQuiet = focusInk.opacity(resolvedFocusInk.quietAlpha)
        let focus = currentFocus
        let activeRollcall = graph.rollcalls.first(where: { !$0.expired })

        return VStack(alignment: .leading, spacing: 2) {
            // Android calibrated 26pt date + weekday (no duplicated week label).
            HStack(alignment: .firstTextBaseline) {
                Text(Date.now, format: .dateTime.month().day())
                    .font(.system(size: WanzaiType.homeDate, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(skyLook.ink)
                Spacer()
                Text(weekdayLabel)
                    .font(.system(size: WanzaiType.secondary, weight: .medium))
                    .foregroundStyle(skyLook.ink.opacity(0.86))
            }
            .offset(x: heroParallax.dateX, y: heroParallax.dateY)
            .padding(.bottom, 4)

            ZStack(alignment: .topLeading) {
                // Glass surface #1: Hero Focus card.
                FocusGlassCardContainer(
                    cornerRadius: 38,
                    isFetching: graph.inFlightCount > 0,
                    isError: graph.lastErrorMessage != nil,
                    backingColor: cardSurface
                ) {
                    VStack(alignment: .leading, spacing: 10) {
                        // Shoulder status block clears the 96pt GrokBall cleanly.
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text("此刻")
                                    .font(.system(size: WanzaiType.caption, weight: .semibold))
                                    .foregroundStyle(WanzaiBrand.indigo)
                                Text(statusTag(for: focus))
                                    .font(.system(size: WanzaiType.micro, weight: .semibold))
                                    .foregroundStyle(focus.isOngoing ? WanzaiBrand.indigo : focusQuiet)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background((focus.isOngoing ? WanzaiBrand.indigo : focusInk).opacity(0.10), in: Capsule())
                            }
                            Text(graph.ballStatusSummary)
                                .font(.system(size: WanzaiType.caption))
                                .foregroundStyle(focusQuiet)
                                .lineLimit(2)
                        }
                        .padding(.leading, 114)
                        .frame(maxWidth: .infinity, minHeight: 46, alignment: .topLeading)

                        HStack(alignment: .center, spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(focus.slot?.courseName ?? (focus.allEndedToday ? "今日课程已结束" : "今天没有排课"))
                                    .font(.system(size: WanzaiType.homeFocus, weight: .semibold))
                                    .foregroundStyle(focusInk)
                                    .lineLimit(2)
                                if let slot = focus.slot {
                                    Text("\(slot.sectionLabel) · \(slot.room) · \(slot.timeLabel)")
                                        .font(.system(size: WanzaiType.secondary))
                                        .foregroundStyle(focusQuiet)
                                        .lineLimit(2)
                                } else {
                                    Text(focus.allEndedToday ? "好好休息，看看明天的课程与待办。" : "保持节奏，处理待办与复习。")
                                        .font(.system(size: WanzaiType.secondary))
                                        .foregroundStyle(focusQuiet)
                                        .lineLimit(2)
                                }
                                if let rollcall = activeRollcall {
                                    Text(rollcall.endTime.isEmpty ? "签到进行中" : "签到进行中 · 截止 \(rollcall.endTime)")
                                        .font(.system(size: WanzaiType.caption, weight: .medium))
                                        .foregroundStyle(WanzaiBrand.warn)
                                        .lineLimit(1)
                                }
                            }
                            Spacer(minLength: 0)
                            if let minutes = focus.minutesRemaining {
                                CountdownRingView(
                                    minutes: minutes,
                                    fraction: focus.fraction,
                                    trackColor: focusInk.opacity(0.14),
                                    accentColor: focus.isOngoing ? WanzaiBrand.indigo : focusInk
                                )
                            }
                        }

                        // Single primary filled button rule (matches Android FocusButton).
                        HStack(spacing: 10) {
                            let rollcallPrimary = activeRollcall != nil
                            Button {
                                WanzaiHaptics.tap()
                                graph.selectedTab = .timetable
                            } label: {
                                Text("看课表")
                                    .font(.system(size: 14, weight: .semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .foregroundStyle(rollcallPrimary ? focusInk : .white)
                                    .background(rollcallPrimary ? focusInk.opacity(0.08) : WanzaiBrand.indigo, in: Capsule())
                            }
                            .buttonStyle(WanzaiPressScaleButtonStyle())

                            Button {
                                WanzaiHaptics.tap()
                                graph.path.append(.rollcall)
                            } label: {
                                Text("签到")
                                    .font(.system(size: 14, weight: .semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .foregroundStyle(rollcallPrimary ? .white : focusInk)
                                    .background(rollcallPrimary ? Color(hex: 0xD14A2E) : focusInk.opacity(0.08), in: Capsule())
                            }
                            .buttonStyle(WanzaiPressScaleButtonStyle())
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)
                }
                .padding(.top, 48)
                .offset(x: heroParallax.cardX, y: heroParallax.cardY)

                // Real GrokBall 96pt warm ceramic sphere perched astride the glass shoulder.
                AiBallView(
                    observation: graph.ballObservation,
                    diameter: 96,
                    statusSummary: graph.ballStatusSummary,
                    onHeroParallax: { parallax in
                        heroParallax = parallax
                    },
                    grokStateOverride: GrokBallState.from(
                        phase: graph.ballObservation.phase,
                        isNight: !(6...21).contains(Calendar.current.component(.hour, from: Date())),
                        hasOngoingClass: focus.isOngoing,
                        hasWaitingRollcall: activeRollcall != nil,
                        hasUrgentTodo: graph.todoBoard.groups.flatMap(\.items).contains { !$0.isCompleted && $0.isUrgent }
                    )
                )
                .padding(.leading, 14)
                .offset(y: heroParallax.contactLiftY)
            }
        }
    }

    /// Glass surface #2: Compact 52pt QuickActions with bare monochrome icons (Android DesignTokens:599).
    private var quickActionsGrid: some View {
        let actions = Array(graph.theme.homeQuickActions.prefix(4))
        return WanzaiGlassGroup(spacing: 10) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                ForEach(actions, id: \.self) { id in
                    if let spec = HomeQuickActionCatalog.all.first(where: { $0.id == id }) {
                        Button {
                            WanzaiHaptics.tap()
                            graph.openQuickAction(id: spec.id)
                        } label: {
                            VStack(spacing: 5) {
                                Image(systemName: spec.symbolName)
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundStyle(WanzaiBrand.ink)
                                Text(spec.title)
                                    .font(.system(size: WanzaiType.caption, weight: .medium))
                                    .foregroundStyle(WanzaiBrand.ink)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, minHeight: 54)
                            .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                        .buttonStyle(WanzaiPressScaleButtonStyle())
                    }
                }
            }
        }
    }

    /// Solid elevated paper card: permanent Rollcall section (warm banner when active).
    private var rollcallSectionCard: some View {
        let activeRollcall = graph.rollcalls.first(where: { !$0.expired })
        return Button {
            WanzaiHaptics.tap()
            graph.path.append(.rollcall)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: activeRollcall != nil ? "bell.badge.fill" : "checkmark.circle")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(activeRollcall != nil ? .white : WanzaiBrand.indigo)
                    .frame(width: 36, height: 36)
                    .background((activeRollcall != nil ? Color(hex: 0xD14A2E) : WanzaiBrand.indigo.opacity(0.10)), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(activeRollcall != nil ? "课堂签到进行中" : "课堂签到")
                        .font(.system(size: WanzaiType.body, weight: .semibold))
                        .foregroundStyle(activeRollcall != nil ? Color(hex: 0xD14A2E) : WanzaiBrand.ink)
                    Text(activeRollcall != nil
                         ? "\(activeRollcall?.title ?? "") · 共 \(graph.activeRollcallCount) 项待处理"
                         : "当前没有进行中的签到")
                        .font(.system(size: WanzaiType.secondary))
                        .foregroundStyle(WanzaiBrand.quiet)
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WanzaiBrand.quiet.opacity(0.7))
            }
            .padding(14)
            .background(activeRollcall != nil ? Color(hex: 0xD14A2E).opacity(colorScheme == .dark ? 0.16 : 0.08) : cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder((activeRollcall != nil ? Color(hex: 0xD14A2E).opacity(0.28) : Color.primary.opacity(0.06)), lineWidth: 0.6))
        }
        .buttonStyle(WanzaiPressScaleButtonStyle())
        .accessibilityIdentifier("card-rollcall")
        .matchedTransitionSource(id: "card-rollcall", in: zoomNamespace)
    }

    /// Solid elevated paper card: full-width Top-3 Todos summary (matches Android TodoSummaryCard).
    private var todoSummaryCard: some View {
        let incomplete = graph.todoBoard.groups
            .flatMap(\.items)
            .filter { !$0.isCompleted }
            .sorted { ($0.isUrgent ? 0 : 1) < ($1.isUrgent ? 0 : 1) }
        let topThree = Array(incomplete.prefix(3))

        return Button {
            WanzaiHaptics.tap()
            graph.path.append(.todoBoard)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("要处理")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(WanzaiBrand.ink)
                    if !incomplete.isEmpty {
                        Text("\(incomplete.count)")
                            .font(.system(size: WanzaiType.caption, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(WanzaiBrand.indigo)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(WanzaiBrand.indigo.opacity(0.10), in: Capsule())
                    }
                    Spacer()
                    Text("去看看")
                        .font(.system(size: WanzaiType.caption, weight: .medium))
                        .foregroundStyle(WanzaiBrand.indigo)
                }

                if topThree.isEmpty {
                    Text("暂无待处理事项")
                        .font(.system(size: WanzaiType.secondary))
                        .foregroundStyle(WanzaiBrand.quiet)
                } else {
                    VStack(spacing: 8) {
                        ForEach(topThree) { item in
                            HStack(spacing: 10) {
                                Image(systemName: item.isUrgent ? "exclamationmark.circle.fill" : "circle")
                                    .font(.system(size: 15))
                                    .foregroundStyle(item.isUrgent ? WanzaiBrand.warn : WanzaiBrand.quiet)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.title)
                                        .font(.system(size: WanzaiType.secondary, weight: .medium))
                                        .foregroundStyle(WanzaiBrand.ink)
                                        .lineLimit(1)
                                    Text("\(item.subtitle) · \(item.deadlineLabel)")
                                        .font(.system(size: WanzaiType.caption))
                                        .foregroundStyle(WanzaiBrand.quiet)
                                        .lineLimit(1)
                                }
                                Spacer()
                            }
                        }
                    }
                }
            }
            .padding(16)
            .background(cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.6))
        }
        .buttonStyle(WanzaiPressScaleButtonStyle())
        .accessibilityIdentifier("card-todos")
        .matchedTransitionSource(id: "card-todos", in: zoomNamespace)
    }

    /// Solid elevated paper card: continuous-rail Today Timeline with glowing current dot & past-course dimming.
    private var todayTimelineCard: some View {
        let now = Date()
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("今天")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(WanzaiBrand.ink)
                Spacer()
                Button("整周") {
                    WanzaiHaptics.tap()
                    graph.selectedTab = .timetable
                }
                .font(.system(size: WanzaiType.caption, weight: .medium))
                .foregroundStyle(WanzaiBrand.indigo)
            }

            if todaySlots.isEmpty {
                Text(graph.lastErrorMessage ?? "课表暂未取到")
                    .font(.system(size: WanzaiType.secondary))
                    .foregroundStyle(WanzaiBrand.quiet)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(todaySlots.enumerated()), id: \.element.id) { index, slot in
                        let timing = slotTiming(slot, now: now)
                        let isPast = timing == .past
                        let isCurrent = timing == .current
                        let startLabel = slot.timeLabel.split(whereSeparator: { $0 == "-" || $0 == "–" }).first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? slot.sectionLabel

                        Button {
                            WanzaiHaptics.tap()
                            graph.path.append(.courseDetail(slot.courseID))
                        } label: {
                            HStack(alignment: .top, spacing: 10) {
                                Text(startLabel)
                                    .font(.system(size: WanzaiType.caption, weight: isCurrent ? .semibold : .regular))
                                    .monospacedDigit()
                                    .foregroundStyle(isCurrent ? WanzaiBrand.indigo : WanzaiBrand.quiet)
                                    .frame(width: 44, alignment: .leading)
                                    .padding(.top, 2)

                                // Continuous vertical rail + hollow/glowing dot.
                                ZStack {
                                    Rectangle()
                                        .fill(Color.primary.opacity(0.10))
                                        .frame(width: 1.5)
                                    Circle()
                                        .fill(isCurrent ? WanzaiBrand.indigo : cardSurface)
                                        .frame(width: isCurrent ? 10 : 8, height: isCurrent ? 10 : 8)
                                        .overlay(Circle().strokeBorder(isCurrent ? WanzaiBrand.indigo : Color.primary.opacity(0.28), lineWidth: 1.5))
                                        .shadow(color: isCurrent ? WanzaiBrand.indigo.opacity(0.45) : .clear, radius: 5)
                                }
                                .frame(width: 14, height: index == todaySlots.count - 1 ? 36 : 48)

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(slot.courseName)
                                            .font(.system(size: WanzaiType.body, weight: isCurrent ? .semibold : .medium))
                                            .foregroundStyle(WanzaiBrand.ink)
                                            .lineLimit(1)
                                        if isCurrent {
                                            Text("现在")
                                                .font(.system(size: WanzaiType.micro, weight: .semibold))
                                                .foregroundStyle(.white)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1)
                                                .background(WanzaiBrand.indigo, in: Capsule())
                                        }
                                    }
                                    Text("\(slot.room) · \(slot.teacher)")
                                        .font(.system(size: WanzaiType.caption))
                                        .foregroundStyle(WanzaiBrand.quiet)
                                        .lineLimit(1)
                                }
                                Spacer()
                            }
                            .opacity(isPast ? 0.46 : 1.0)
                        }
                        .buttonStyle(WanzaiPressScaleButtonStyle())
                    }
                }
            }
        }
        .padding(16)
        .background(cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.6))
    }

    /// Solid elevated paper card: Campus Run summary (honest unknown state when no live SZTY data).
    private var campusRunCard: some View {
        Button {
            WanzaiHaptics.tap()
            graph.path.append(.szty)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("校园跑")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(WanzaiBrand.ink)
                    Spacer()
                    Text(graph.isDemo ? "演示" : "数智体育")
                        .font(.system(size: WanzaiType.micro, weight: .medium))
                        .foregroundStyle(WanzaiBrand.quiet)
                }
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("—")
                        .font(.system(size: 28, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(WanzaiBrand.ink)
                    Text("km")
                        .font(.system(size: WanzaiType.secondary))
                        .foregroundStyle(WanzaiBrand.quiet)
                    Spacer()
                    Text("查看记录 ›")
                        .font(.system(size: WanzaiType.caption, weight: .medium))
                        .foregroundStyle(WanzaiBrand.indigo)
                }
                ProgressView(value: 0.0)
                    .tint(WanzaiBrand.indigo)
                Text("需绑定数智体育凭据后同步真实里程")
                    .font(.system(size: WanzaiType.caption))
                    .foregroundStyle(WanzaiBrand.quiet)
            }
            .padding(16)
            .background(cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.6))
        }
        .buttonStyle(WanzaiPressScaleButtonStyle())
    }

    private var weekdayLabel: String {
        let names = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]
        let idx = Calendar.current.component(.weekday, from: Date()) - 1
        return names.indices.contains(idx) ? names[idx] : ""
    }

    private enum SlotTiming { case past, current, upcoming }

    private func slotTiming(_ slot: ScheduleSlot, now: Date) -> SlotTiming {
        let cal = Calendar.current
        func parse(_ sub: Substring?) -> Date? {
            guard let sub else { return nil }
            let parts = sub.trimmingCharacters(in: .whitespaces).split(separator: ":")
            guard parts.count >= 2, let h = Int(parts[0]), let m = Int(parts[1]) else { return nil }
            return cal.date(bySettingHour: h, minute: m, second: 0, of: now)
        }
        let segs = slot.timeLabel.split(whereSeparator: { $0 == "-" || $0 == "–" })
        guard let start = parse(segs.first) else { return .upcoming }
        let end = segs.count >= 2 ? parse(segs[1]) ?? start.addingTimeInterval(90 * 60) : start.addingTimeInterval(90 * 60)
        if now >= end { return .past }
        if now >= start { return .current }
        return .upcoming
    }

    private struct FocusState {
        let slot: ScheduleSlot?
        let isOngoing: Bool
        let minutesRemaining: Int?
        let fraction: Double
        let allEndedToday: Bool
    }

    private var currentFocus: FocusState {
        let now = Date()
        let cal = Calendar.current
        func parseTime(_ text: Substring?) -> Date? {
            guard let text else { return nil }
            let comps = text.trimmingCharacters(in: .whitespaces).split(separator: ":")
            guard comps.count >= 2, let h = Int(comps[0]), let m = Int(comps[1]) else { return nil }
            return cal.date(bySettingHour: h, minute: m, second: 0, of: now)
        }
        var upcoming: (ScheduleSlot, Date)?
        for slot in todaySlots {
            let parts = slot.timeLabel.split(whereSeparator: { $0 == "-" || $0 == "–" })
            guard let start = parseTime(parts.first) else { continue }
            let end = parts.count >= 2 ? parseTime(parts[1]) : start.addingTimeInterval(90 * 60)
            if let end, now >= start && now < end {
                let total = max(60, end.timeIntervalSince(start))
                let rem = max(0, Int(ceil(end.timeIntervalSince(now) / 60)))
                let frac = min(1, max(0, now.timeIntervalSince(start) / total))
                return FocusState(slot: slot, isOngoing: true, minutesRemaining: rem, fraction: frac, allEndedToday: false)
            }
            if now < start {
                if upcoming == nil || start < upcoming!.1 { upcoming = (slot, start) }
            }
        }
        if let (slot, start) = upcoming {
            let mins = max(1, Int(ceil(start.timeIntervalSince(now) / 60)))
            let frac = mins <= 60 ? Double(60 - mins) / 60.0 : -1
            return FocusState(slot: slot, isOngoing: false, minutesRemaining: mins, fraction: frac, allEndedToday: false)
        }
        return FocusState(slot: nil, isOngoing: false, minutesRemaining: nil, fraction: -1, allEndedToday: !todaySlots.isEmpty)
    }

    private func statusTag(for focus: FocusState) -> String {
        if graph.inFlightCount > 0 { return "读取中" }
        if graph.lastErrorMessage != nil { return "异常" }
        if focus.isOngoing { return "上课中" }
        if focus.slot != nil { return "下一节" }
        if focus.allEndedToday { return "已下课" }
        return "今日无课"
    }
}
