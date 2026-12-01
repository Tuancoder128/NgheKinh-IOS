import SwiftUI

private enum PlayerSheet: String, Identifiable {
    case loop, speed, sleep, queue, info

    var id: String { rawValue }
}

private let speeds: [Double] = [0.75, 1, 1.25, 1.5, 2]
private let sleepMinutes = [15, 30, 45, 60, 90]
private let loopOptions: [(mode: LoopMode, label: String)] = [
    (.off, "Không lặp"),
    (.all, "Lặp cả danh sách"),
    (.one, "Lặp bài này mãi"),
    (.times(3), "Tụng 3 lần mỗi bài"),
    (.times(7), "Tụng 7 lần mỗi bài"),
    (.times(21), "Tụng 21 lần mỗi bài"),
    (.times(108), "Tụng 108 lần mỗi bài"),
]

/// Chữ sáng của câu đang tụng trong lời chạy theo audio.
private let lyricsHighlight = Color(argb: 0xFFFF_D68A)

private func loopLabel(_ mode: LoopMode) -> String {
    switch mode {
    case .off: return "Lặp"
    case .all: return "Lặp DS"
    case .one: return "Lặp bài"
    case .times(let count): return "\(count) lần"
    }
}

/// 1 -> "1x", 1.25 -> "1.25x".
private func speedLabel(_ speed: Double) -> String {
    speed.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(speed))x" : "\(speed)x"
}

/**
 Màn hình đang phát, như khu rừng lúc sớm: nền mang màu của bài, lá Bồ-đề vàng trong vòng sáng (hay lời kinh chạy theo
 tiếng tụng), tên bài và người tụng, thanh tua, các nút phát, và thanh công cụ Lặp · Tốc độ · Hẹn giờ · Danh sách ở đáy.
 */
struct PlayerScreen: View {
    let onClose: () -> Void
    @EnvironmentObject private var container: AppContainer

    var body: some View {
        PlayerView(container: container, onClose: onClose)
    }
}

private struct PlayerView: View {
    let onClose: () -> Void
    @StateObject private var model: PlayerModel
    @EnvironmentObject private var player: PlayerController
    @EnvironmentObject private var catalogStore: CatalogStore
    @EnvironmentObject private var userData: UserDataStore
    @State private var sheet: PlayerSheet?
    /// Bài có lời gắn với audio thì hiện lời chạy thay chỗ lá Bồ-đề; nút "Ẩn / Hiện lời kinh" bật, tắt.
    @State private var showLyrics = true
    @State private var breathing = false

    init(container: AppContainer, onClose: @escaping () -> Void) {
        self.onClose = onClose
        _model = StateObject(wrappedValue: PlayerModel(container: container))
    }

    private var catalog: Catalog { catalogStore.catalog }
    private var track: Track? { player.nowPlaying.trackId.flatMap { catalog.trackById[$0] } }
    private var category: Category? { track.flatMap { catalog.categoryById[$0.categoryId] } }

    var body: some View {
        let nowPlaying = player.nowPlaying
        let palette = PlayerPalette.of(category)
        let durationMs = nowPlaying.durationMs > 0 ? nowPlaying.durationMs : Int64(track?.durationSec ?? 0) * 1000
        ZStack {
            PlayerBackdrop(palette: palette)
            VStack(spacing: 0) {
                topBar
                center(palette: palette, isPlaying: nowPlaying.isPlaying)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                lyricsControls
                titleRow(nowPlaying).padding(.top, 16)
                statusPills.padding(.top, 10)
                GoldenSeekBar(clock: player.clock, durationMs: durationMs, onSeekTo: { player.seekTo($0) })
                    .padding(.top, 14)
                controls(nowPlaying, onCream: palette.onCream).padding(.top, 4)
                PlayerToolbar(actions: toolbarActions(nowPlaying), background: palette.toolbar).padding(.top, 20)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 8)
        }
        .animation(.easeInOut(duration: 0.7), value: palette)
        // Chạm vào chỗ trống không lọt xuống màn hình bên dưới.
        .contentShape(Rectangle())
        .onTapGesture {}
        .sheet(item: $sheet) { which in sheetView(which, palette: palette) }
    }

    // MARK: - Các phần

    private var topBar: some View {
        HStack(spacing: 0) {
            Button(action: onClose) {
                Image(systemName: "chevron.down")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundColor(playerCream)
                    .frame(width: 48, height: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Thu nhỏ")
            VStack(spacing: 0) {
                Text("ĐANG PHÁT").appFont(.labelLarge).tracking(3).foregroundColor(playerCream.opacity(0.7))
                Text(category?.title ?? "")
                    .appFont(.titleLarge, weight: .medium)
                    .foregroundColor(playerCream)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            Button { sheet = .info } label: {
                Image(systemName: "info.circle")
                    .font(.system(size: 24))
                    .foregroundColor(playerCream)
                    .frame(width: 48, height: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Thông tin bài kinh")
        }
    }

    @ViewBuilder
    private func center(palette: PlayerPalette, isPlaying: Bool) -> some View {
        if let document = model.lyrics, showLyrics {
            LyricsPanel(
                document: document,
                clock: player.clock,
                trackId: player.nowPlaying.trackId,
                anchors: userData.lyricsAnchors[document.anchorKey] ?? [],
                textSize: model.textSize.value,
                background: palette.middle,
                onSync: { model.syncLyrics(to: $0) },
                onReset: { model.resetLyricsSync() },
                onTextSizeChange: { model.setLyricsTextSize($0) }
            )
        } else {
            // Lá Bồ-đề "thở" chậm khi đang phát, tạo cảm giác tĩnh tâm; tạm dừng thì lá đứng yên.
            GeometryReader { geometry in
                LeafArtwork(ringSize: min(geometry.size.width, geometry.size.height) * 0.84)
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .scaleEffect(breathing ? 1.035 : 1)
            }
            .onAppear { setBreathing(isPlaying) }
            .onChange(of: isPlaying) { setBreathing($0) }
        }
    }

    private func setBreathing(_ playing: Bool) {
        if playing {
            withAnimation(.easeInOut(duration: 4).repeatForever(autoreverses: true)) { breathing = true }
        } else {
            withAnimation(.easeOut(duration: 0.6)) { breathing = false }
        }
    }

    /// Bài có lời chạy: nút ẩn / hiện lời kinh; đang hiện lời thì thêm hai nút đổi cỡ chữ.
    @ViewBuilder
    private var lyricsControls: some View {
        if let document = model.lyrics {
            HStack {
                if !showLyrics { Spacer(minLength: 0) }
                LyricsToggle(showing: showLyrics) { showLyrics.toggle() }
                Spacer(minLength: 0)
                if showLyrics && !document.reading.lines.isEmpty {
                    TextSizeButtons(
                        textSize: model.textSize.value,
                        onTextSizeChange: { model.setLyricsTextSize($0) },
                        buttonSize: 44,
                        background: playerCream.opacity(0.14),
                        foreground: playerCream
                    )
                }
            }
            .padding(.top, 8)
        }
    }

    private func titleRow(_ nowPlaying: NowPlaying) -> some View {
        let title = track?.title ?? nowPlaying.title
        let subtitle = track?.reciter ?? nowPlaying.subtitle
        let isFavorite = track.map { userData.favorites.contains($0.id) } ?? false
        return HStack(spacing: 0) {
            // Chừa bên trái một khoảng bằng nút "Yêu thích" bên phải, để tên bài nằm chính giữa.
            Spacer().frame(width: 48)
            VStack(spacing: 6) {
                Text(title)
                    .appFont(.headlineSmall)
                    .foregroundColor(playerCream)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                if !subtitle.trimmingCharacters(in: .whitespaces).isEmpty {
                    Text(subtitle)
                        .appFont(.bodyLarge)
                        .tracking(0.6)
                        .foregroundColor(playerCream.opacity(0.72))
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity)
            if let track {
                Button { model.toggleFavorite(track.id) } label: {
                    Image(systemName: isFavorite ? "heart.fill" : "heart")
                        .font(.system(size: 24))
                        .foregroundColor(isFavorite ? playerGold : playerCream.opacity(0.8))
                        .frame(width: 48, height: 48)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isFavorite ? "Bỏ yêu thích" : "Yêu thích")
            } else {
                Spacer().frame(width: 48)
            }
        }
    }

    /// Lần tụng thứ mấy, hẹn giờ tắt còn bao lâu (đếm ngược từng giây).
    @ViewBuilder
    private var statusPills: some View {
        let loop: String? = {
            if case .times(let count) = player.loopMode { return "Lần \(min(player.loopIndex, count))/\(count)" }
            return nil
        }()
        if loop != nil || player.sleepTimer != .off {
            TimelineView(.periodic(from: .now, by: 1)) { timeline in
                HStack(spacing: 8) {
                    if let loop { StatusPill(text: loop) }
                    switch player.sleepTimer {
                    case .at(let end):
                        StatusPill(text: "Tắt sau \(formatClock(remainingMs(end, now: timeline.date)))")
                    case .endOfTrack:
                        StatusPill(text: "Tắt khi hết bài")
                    case .off:
                        EmptyView()
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func controls(_ nowPlaying: NowPlaying, onCream: Color) -> some View {
        HStack {
            PlayerControlButton(systemImage: "gobackward.10", description: "Lùi 10 giây", iconSize: 32) {
                player.seekBack()
            }
            Spacer(minLength: 0)
            PlayerControlButton(systemImage: "backward.end.fill", description: "Về đầu bài / bài trước", iconSize: 40) {
                player.skipPrevious()
            }
            Spacer(minLength: 0)
            PlayPauseButton(isPlaying: nowPlaying.isPlaying, isBuffering: nowPlaying.isBuffering, onCream: onCream) {
                player.togglePlayPause()
            }
            Spacer(minLength: 0)
            PlayerControlButton(systemImage: "forward.end.fill", description: "Bài kế", iconSize: 40,
                                enabled: nowPlaying.hasNext) {
                player.skipNext()
            }
            Spacer(minLength: 0)
            PlayerControlButton(systemImage: "goforward.10", description: "Tới 10 giây", iconSize: 32) {
                player.seekForward()
            }
        }
    }

    private func toolbarActions(_ nowPlaying: NowPlaying) -> [ToolbarAction] {
        let loopMode = player.loopMode
        let repeatsOne: Bool
        switch loopMode {
        case .one, .times: repeatsOne = true
        default: repeatsOne = false
        }
        return [
            ToolbarAction(systemImage: repeatsOne ? "repeat.1" : "repeat", label: loopLabel(loopMode),
                          active: loopMode != .off) { sheet = .loop },
            ToolbarAction(systemImage: "speedometer", label: nowPlaying.speed == 1 ? "Tốc độ" : speedLabel(nowPlaying.speed),
                          active: nowPlaying.speed != 1) { sheet = .speed },
            ToolbarAction(systemImage: "timer", label: "Hẹn giờ", active: player.sleepTimer != .off) { sheet = .sleep },
            ToolbarAction(systemImage: "list.bullet", label: "Danh sách", active: false) { sheet = .queue },
        ]
    }

    // MARK: - Các bảng

    @ViewBuilder
    private func sheetView(_ which: PlayerSheet, palette: PlayerPalette) -> some View {
        switch which {
        case .loop:
            OptionSheet(
                title: "Lặp lại",
                subtitle: "Chạm vào dòng để chọn",
                options: loopOptions.map { (label: $0.label, selected: $0.mode == player.loopMode) },
                palette: palette,
                onSelect: { player.setLoopMode(loopOptions[$0].mode) },
                onDismiss: { sheet = nil }
            )
        case .speed:
            OptionSheet(
                title: "Tốc độ",
                subtitle: "1x là tốc độ bình thường",
                options: speeds.map { (label: speedLabel($0), selected: $0 == player.nowPlaying.speed) },
                palette: palette,
                onSelect: { model.setSpeed(speeds[$0]) },
                onDismiss: { sheet = nil }
            )
        case .sleep:
            SleepSheet(palette: palette, onDismiss: { sheet = nil })
        case .queue:
            QueueSheet(
                queue: model.queueEntries(),
                currentIndex: player.nowPlaying.queueIndex,
                isPlaying: player.nowPlaying.isPlaying,
                palette: palette,
                onSelect: { player.skipTo($0) },
                onDismiss: { sheet = nil }
            )
        case .info:
            TrackInfoSheet(
                track: track,
                category: category,
                source: track.flatMap { catalog.sourceById[$0.sourceId] },
                onDismiss: { sheet = nil }
            )
        }
    }
}

/// Còn bao lâu nữa (ms) tới lúc [end].
private func remainingMs(_ end: Date, now: Date) -> Int64 {
    Int64(max(0, end.timeIntervalSince(now)) * 1000)
}

/// Bảng hẹn giờ tắt: đang hẹn giờ thì ghi luôn còn bao lâu nữa tắt, đếm ngược từng giây.
private struct SleepSheet: View {
    let palette: PlayerPalette
    let onDismiss: () -> Void
    @EnvironmentObject private var player: PlayerController

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            sheet(now: timeline.date)
        }
    }

    private func sheet(now: Date) -> OptionSheet {
        let timer = player.sleepTimer
        let subtitle: String
        switch timer {
        case .at(let end): subtitle = "Sẽ tắt sau \(formatClock(remainingMs(end, now: now)))"
        case .endOfTrack: subtitle = "Sẽ tắt khi hết bài này"
        case .off: subtitle = "Tự dừng phát khi hết giờ đã chọn"
        }
        return OptionSheet(
                title: "Hẹn giờ tắt",
                subtitle: subtitle,
                options: [(label: "Tắt hẹn giờ", selected: timer == .off)] +
                    sleepMinutes.map { (label: "\($0) phút", selected: false) } +
                    [(label: "Khi hết bài này", selected: timer == .endOfTrack)],
                palette: palette,
                // Hẹn theo phút thì không thẻ nào được tô vàng, nên dòng còn bao lâu nữa tắt phải thật dễ thấy.
                highlightSubtitle: timer != .off,
                onSelect: { index in
                    if index == 0 {
                        player.cancelSleepTimer()
                    } else if index <= sleepMinutes.count {
                        player.setSleepTimer(minutes: sleepMinutes[index - 1])
                    } else {
                        player.sleepAtEndOfTrack()
                    }
                },
                onDismiss: onDismiss
            )
    }
}

/**
 Lời kinh chạy theo tiếng tụng, thay chỗ lá Bồ-đề: câu đang tụng tô sáng và tự cuộn theo. Lời lệch với tiếng tụng thì
 chạm vào câu ngay khi câu đó bắt đầu được tụng để chỉnh lại. Chụm/mở hai ngón tay để đổi cỡ chữ, như nút A−/A+ ở dưới.
 Vị trí phát đọc ở đây (đổi mỗi nửa giây), nên chỉ phần lời vẽ lại.
 */
private struct LyricsPanel: View {
    let document: LyricsDocument
    @ObservedObject var clock: PlaybackClock
    let trackId: String?
    let anchors: [LyricsAnchor]
    let textSize: Double
    let background: Color
    let onSync: (Int) -> Void
    let onReset: () -> Void
    let onTextSizeChange: (Double) -> Void
    @Environment(\.appColors) private var baseColors
    @Environment(\.textScale) private var textScale
    @State private var pinchBase: Double?

    var body: some View {
        let lines = document.reading.lines
        if lines.isEmpty {
            // Muốn có lời thì dán lời kinh vào file lời của bài rồi build lại app.
            Text("Bài này chưa có lời.")
                .appFont(.bodyLarge)
                .foregroundColor(playerCream.opacity(0.8))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ReadingLinesList(
                lines: lines,
                position: position,
                textSize: textSize,
                appearance: ReadingAppearance(),
                colors: colors,
                textScale: textScale,
                onSelectLine: onSync,
                onMarkClick: nil,
                bottomPadding: 8,
                horizontalPadding: 0,
                jumpToLine: nil,
                onJumpHandled: {},
                onVisibleLinesChange: { _ in },
                header: header,
                belowLine: { _ in EmptyView() }
            )
            .simultaneousGesture(
                MagnificationGesture()
                    .onChanged { scale in
                        let base = pinchBase ?? textSize
                        if pinchBase == nil { pinchBase = textSize }
                        onTextSizeChange((base * Double(scale)).clamped(minReadingTextSize, maxReadingTextSize))
                    }
                    .onEnded { _ in pinchBase = nil }
            )
        }
    }

    /// Câu ước lượng đang được tụng, theo vị trí phát và các mốc người nghe đã chỉnh.
    private var position: ReadPosition? {
        guard let trackId, let trackStart = document.trackStartMs[trackId] else { return nil }
        let sung = estimateWordsSung(timeMs: trackStart + clock.positionMs, totalMs: document.totalMs,
                                     totalWords: document.reading.words.count, anchors: anchors)
        return document.reading.positionOf(sung)
    }

    /// Chữ màu kem trên nền tối: dùng lại cách vẽ dòng của màn hình đọc với bảng màu sáng trên nền tối.
    private var colors: AppColors {
        var colors = baseColors
        colors.onSurface = playerCream
        colors.onSurfaceVariant = playerCream.opacity(0.6)
        colors.primary = lyricsHighlight
        colors.onPrimary = Color(argb: 0xFF3B_2A0C)
        colors.secondary = playerCream.opacity(0.85)
        colors.primaryContainer = playerCream.opacity(0.16)
        colors.background = background
        colors.isDark = true
        return colors
    }

    private var header: some View {
        VStack(spacing: 0) {
            Text("Chữ chạy lệch? Chạm vào câu ngay khi thầy bắt đầu tụng câu đó để chỉnh.")
                .appFont(.bodySmall)
                .foregroundColor(playerCream.opacity(0.7))
                .multilineTextAlignment(.center)
            if !anchors.isEmpty {
                Button(action: onReset) {
                    Text("Bỏ các mốc đã chỉnh").appFont(.labelLarge).foregroundColor(lyricsHighlight)
                }
                .buttonStyle(.plain)
                .frame(minHeight: 44)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 8)
    }
}

/// Thông tin bài kinh: người tụng, chủ đề, thời lượng, lời giới thiệu, lời kinh, nguồn và giấy phép.
private struct TrackInfoSheet: View {
    let track: Track?
    let category: Category?
    let source: Source?
    let onDismiss: () -> Void
    @Environment(\.appColors) private var colors
    @Environment(\.openURL) private var openURL

    var body: some View {
        let meta = [track?.reciter, category?.title, formatLength(track?.durationSec)].compactMap { $0 }
            .joined(separator: " · ")
        VStack(spacing: 0) {
            SheetHeader(title: track?.title ?? "", subtitle: meta.nonEmpty, onClose: onDismiss)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if let description = track?.description {
                        Text(description).appFont(.bodyMedium).foregroundColor(colors.onSurface).padding(.bottom, 20)
                    }
                    Text("Lời kinh").appFont(.titleMedium).foregroundColor(colors.onSurface)
                    if let text = track?.text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text(text).appFont(size: 16, lineHeight: 28).foregroundColor(colors.onSurface).padding(.top, 6)
                    } else {
                        Text("Chưa có lời kinh cho bài này.").appFont(.bodyMedium)
                            .foregroundColor(colors.onSurfaceVariant).padding(.top, 6)
                    }
                    Text("Nguồn").appFont(.titleMedium).foregroundColor(colors.onSurface).padding(.top, 20)
                    Text(source?.name ?? "Không rõ").appFont(.bodyMedium).foregroundColor(colors.onSurface).padding(.top, 6)
                    Text("Giấy phép: \(source?.license ?? "chưa ghi rõ")").appFont(.bodySmall)
                        .foregroundColor(colors.onSurfaceVariant)
                    if let note = source?.note {
                        Text(note).appFont(.bodySmall).foregroundColor(colors.error)
                    }
                    HStack(spacing: 4) {
                        if let page = (track?.pageUrl ?? source?.url).flatMap(URL.init(string:)) {
                            Button { openURL(page) } label: { Text("Mở trang nguồn").appFont(.labelLarge) }
                                .appStyle(.text, minHeight: 44, horizontalPadding: 12)
                        }
                        if let license = source?.licenseUrl.flatMap(URL.init(string:)) {
                            Button { openURL(license) } label: { Text("Xem giấy phép").appFont(.labelLarge) }
                                .appStyle(.text, minHeight: 44, horizontalPadding: 12)
                        }
                    }
                    .padding(.top, 4)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
                .padding(.bottom, 16)
            }
        }
        .appSheetBackground(colors.surfaceContainerLow)
        .presentationDetents([.medium, .large])
    }
}
