import SwiftUI
import UIKit

/**
 Thanh tiến độ dưới thanh tiêu đề: phần đã tụng (0 đến 1), tên phần đang tụng (quyển, phẩm…) nếu có, và số phút còn
 lại theo nhịp đang chọn ([minutesLeft] nil thì không ghi).
 */
struct ReadingProgressBar: Equatable {
    let fraction: Double
    let partTitle: String?
    var minutesLeft: Double?
}

/// Giãn dòng so với cỡ chữ: thường, và rộng (chọn trong nút "Aa").
private let lineHeightFactor: CGFloat = 1.55
private let wideLineHeightFactor: CGFloat = 1.9
/// Độ đậm của câu đã tụng trên nền sáng (Giấy kem, Rõ nét) và nền tối.
private let readOpacityLight = 0.7
private let readOpacityDark = 0.45
/// Lời nhắc người đọc tự nói: nền vàng như bút đánh dấu, trên nền sáng và nền tối; dòng đã đọc qua thì nền mờ đi.
private let promptLight = Color(argb: 0xFFFF_E07A)
private let onPromptLight = Color(argb: 0xFF3A_2A00)
private let promptDark = Color(argb: 0xFF5C_4700)
private let onPromptDark = Color(argb: 0xFFFF_E6A0)
private let markReadOpacity = 0.4
/// Cỡ chữ "Lần 2/3" so với chữ của câu.
private let roundLabelScale: CGFloat = 0.9
private let noBreakSpace = "\u{00A0}"
/// Địa chỉ giả của đoạn được đánh dấu trong dòng (như chỗ tên người khấn): chạm vào thì mở ô sửa đúng chỗ đó.
private let markScheme = "nghekinh-mark"

/**
 Màn hình đọc chữ to dùng chung cho văn khấn và bài tụng, chỉnh cỡ chữ bằng nút A−/A+ hoặc chụm/mở hai ngón tay, đổi
 nền, kiểu chữ và cách hiện (cả bài hay từng câu; mở bài nào cũng hiện cả bài trước) bằng nút "Aa". Hai cách cho chữ
 chạy: "Tự chạy" (chữ sáng dần theo nhịp, có đếm ngược và tiếng chuông), hoặc "Câu tiếp" (người tụng tự bấm sang câu
 theo sức mình). Câu đang tụng tô nền đậm, chữ đang tụng có ô sáng riêng, câu đã tụng mờ đi, và bài tự cuộn theo. Màn
 hình giữ sáng trong lúc đọc để không tắt giữa chừng.

 - lines: các dòng của bài; nil khi bài đang tải thì chỉ hiện thanh tiêu đề và vòng tròn đang tải
 - verb: việc người dùng làm, "đọc" hay "tụng", dùng trong lời nhắc
 - header: phần đầu bài (tên bài, lời dặn), cuộn cùng bài
 - progress: thanh tiến độ dưới thanh tiêu đề; nil thì không hiện
 - jumpToLine: cuộn ngay tới dòng này (như khi chọn tụng tiếp chỗ dở), xong thì gọi [onJumpHandled]
 - belowLine: thêm nội dung ngay dưới một dòng (theo số thứ tự dòng), như các nút chọn điều cầu nguyện
 - aboveControls: thêm nội dung ngay trên các nút cho chữ chạy, như lời hỏi tụng tiếp chỗ dở
 - onMarkClick: chạm vào một đoạn được đánh dấu trong dòng (LineMark.key), như chỗ tên người khấn trong văn khấn
 */
struct ReadingScreen<Header: View, BelowLine: View, AboveControls: View>: View {
    let title: String
    let lines: [ReadingLine]?
    let textSize: Double
    let appearance: ReadingAppearance
    let readAlong: ReadAlongUiState
    let verb: String
    let pace: ChantPace
    let onBack: () -> Void
    let onTextSizeChange: (Double) -> Void
    let onAppearanceChange: (ReadingAppearance) -> Void
    let onTogglePace: () -> Void
    let onPaceChange: (ChantPace) -> Void
    let onStep: () -> Void
    let onStepBack: () -> Void
    let onUndoJump: () -> Void
    let onSelectLine: (Int) -> Void
    let onVisibleLinesChange: (ClosedRange<Int>) -> Void
    let progress: ReadingProgressBar?
    let onOpenContents: (() -> Void)?
    let jumpToLine: Int?
    let onJumpHandled: () -> Void
    let onMarkClick: ((String) -> Void)?
    let header: Header
    let belowLine: (Int) -> BelowLine
    let aboveControls: AboveControls

    @Environment(\.appColors) private var baseColors
    @Environment(\.textScale) private var textScale
    @State private var showAppearance = false
    /// Cách hiện chữ của lần mở bài này: bài nào cũng mở ra ở "Cả bài", chọn "Từng câu" chỉ giữ tới lúc rời bài.
    @State private var layout: ReadingLayout = .all
    /// Dòng đầu tiên đang thấy ở cách xem cả bài: chuyển sang xem từng câu thì hiện câu đó.
    @State private var viewLine = 0
    /// Cỡ chữ lúc bắt đầu chụm hai ngón tay.
    @State private var pinchBase: Double?

    init(
        title: String,
        lines: [ReadingLine]?,
        textSize: Double,
        appearance: ReadingAppearance,
        readAlong: ReadAlongUiState,
        verb: String,
        pace: ChantPace,
        onBack: @escaping () -> Void,
        onTextSizeChange: @escaping (Double) -> Void,
        onAppearanceChange: @escaping (ReadingAppearance) -> Void,
        onTogglePace: @escaping () -> Void,
        onPaceChange: @escaping (ChantPace) -> Void,
        onStep: @escaping () -> Void,
        onStepBack: @escaping () -> Void,
        onUndoJump: @escaping () -> Void,
        onSelectLine: @escaping (Int) -> Void,
        onVisibleLinesChange: @escaping (ClosedRange<Int>) -> Void,
        progress: ReadingProgressBar? = nil,
        onOpenContents: (() -> Void)? = nil,
        jumpToLine: Int? = nil,
        onJumpHandled: @escaping () -> Void = {},
        onMarkClick: ((String) -> Void)? = nil,
        @ViewBuilder header: () -> Header,
        @ViewBuilder belowLine: @escaping (Int) -> BelowLine,
        @ViewBuilder aboveControls: () -> AboveControls
    ) {
        self.title = title
        self.lines = lines
        self.textSize = textSize
        self.appearance = appearance
        self.readAlong = readAlong
        self.verb = verb
        self.pace = pace
        self.onBack = onBack
        self.onTextSizeChange = onTextSizeChange
        self.onAppearanceChange = onAppearanceChange
        self.onTogglePace = onTogglePace
        self.onPaceChange = onPaceChange
        self.onStep = onStep
        self.onStepBack = onStepBack
        self.onUndoJump = onUndoJump
        self.onSelectLine = onSelectLine
        self.onVisibleLinesChange = onVisibleLinesChange
        self.progress = progress
        self.onOpenContents = onOpenContents
        self.jumpToLine = jumpToLine
        self.onJumpHandled = onJumpHandled
        self.onMarkClick = onMarkClick
        self.header = header()
        self.belowLine = belowLine
        self.aboveControls = aboveControls()
    }

    var body: some View {
        let colors = appearance.theme.colors(baseColors)
        VStack(spacing: 0) {
            ReadingHeader(
                title: title,
                textSize: textSize,
                onTextSizeChange: onTextSizeChange,
                onBack: onBack,
                onOpenAppearance: { showAppearance = true },
                progress: lines == nil ? nil : progress,
                onOpenContents: lines == nil ? nil : onOpenContents
            )
            if let lines {
                ZStack(alignment: .bottom) {
                    linesView(lines, colors: colors)
                    if let count = readAlong.countdown {
                        CountdownOverlay(count: count)
                    }
                    if !lines.isEmpty {
                        VStack(spacing: 0) {
                            aboveControls
                            FollowControls(
                                readAlong: readAlong,
                                verb: verb,
                                onTogglePace: onTogglePace,
                                onStep: onStep,
                                onStepBack: onStepBack,
                                onUndoJump: onUndoJump
                            )
                        }
                        .padding(16)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // Đang tự chạy: hàng nút dừng, tốc độ, chuông nằm sát đáy, dưới vùng chữ, nên không che câu nào.
                if !lines.isEmpty && readAlong.pacing {
                    PacingBar(pace: pace, onStop: onTogglePace, onPaceChange: onPaceChange)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            } else {
                ProgressView()
                    .controlSize(.large)
                    .tint(colors.primary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: readAlong.pacing)
        .background(colors.background.ignoresSafeArea())
        .foregroundColor(colors.onBackground)
        .environment(\.appColors, colors)
        // Ngoài phần đã đổi màu, để ô "Thường" trong bảng chọn hiện đúng màu của app.
        .sheet(isPresented: $showAppearance) {
            ReadingAppearanceSheet(
                appearance: appearance,
                layout: layout,
                onChange: onAppearanceChange,
                onLayoutChange: { layout = $0 },
                onDismiss: { showAppearance = false }
            )
        }
        // Giữ màn hình sáng khi đang đọc.
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    @ViewBuilder
    private func linesView(_ lines: [ReadingLine], colors: AppColors) -> some View {
        if layout == .line && !lines.isEmpty {
            let focusLine = (readAlong.position?.line ?? viewLine).clamped(0, lines.count - 1)
            ReadingSingleLine(
                lines: lines,
                focusLine: focusLine,
                position: readAlong.position,
                textSize: textSize,
                appearance: appearance,
                colors: colors,
                textScale: textScale,
                // Chạm vào vùng chữ là "Câu tiếp"; đang tự chạy thì không, để khỏi chạm nhầm.
                onTap: readAlong.pacing ? nil : onStep,
                onMarkClick: onMarkClick,
                bottomPadding: 240
            )
            .simultaneousGesture(pinchGesture)
            .onAppear {
                if let jumpToLine {
                    viewLine = jumpToLine
                    onJumpHandled()
                }
                // Chỗ bắt đầu chạy và chỗ lưu tụng dở tính theo câu đang hiện.
                onVisibleLinesChange(focusLine...focusLine)
            }
            .onChange(of: focusLine) { line in onVisibleLinesChange(line...line) }
            .onChange(of: jumpToLine) { line in
                guard let line else { return }
                viewLine = line
                onJumpHandled()
            }
        } else {
            ReadingLinesList(
                lines: lines,
                position: readAlong.position,
                textSize: textSize,
                appearance: appearance,
                colors: colors,
                textScale: textScale,
                onSelectLine: readAlong.pacing || readAlong.stepping ? onSelectLine : nil,
                onMarkClick: onMarkClick,
                bottomPadding: 280,
                jumpToLine: jumpToLine,
                onJumpHandled: onJumpHandled,
                onVisibleLinesChange: { visible in
                    viewLine = visible.lowerBound
                    onVisibleLinesChange(visible)
                },
                header: header,
                belowLine: belowLine
            )
            .simultaneousGesture(pinchGesture)
        }
    }

    /// Chụm/mở hai ngón tay để đổi cỡ chữ; vuốt một ngón vẫn để cuộn bài như thường.
    private var pinchGesture: some Gesture {
        MagnificationGesture()
            .onChanged { scale in
                let base = pinchBase ?? textSize
                if pinchBase == nil { pinchBase = textSize }
                onTextSizeChange((base * Double(scale)).clamped(minReadingTextSize, maxReadingTextSize))
            }
            .onEnded { _ in pinchBase = nil }
    }
}

// MARK: - Phần đầu

/**
 Phần đầu màn hình đọc, gom gọn để dành chỗ cho chữ kinh. Hàng trên: nút quay lại, tên bài, các nút A−, A+, Aa và nút
 ☰ Mục lục (khi bài có mục lục). Hàng dưới: "Đã tụng 42% · còn khoảng 25 phút", kèm tên phần đang tụng nếu bài chia
 phần (chạm vào cũng mở mục lục), rồi vạch tiến độ mỏng.
 */
private struct ReadingHeader: View {
    let title: String
    let textSize: Double
    let onTextSizeChange: (Double) -> Void
    let onBack: () -> Void
    let onOpenAppearance: () -> Void
    let progress: ReadingProgressBar?
    let onOpenContents: (() -> Void)?
    @Environment(\.appColors) private var colors

    /// Cỡ các nút A−, A+, Aa, ☰: nhỏ hơn 48 một chút để tên bài còn chỗ.
    private static let buttonSize: CGFloat = 44
    private static let spacing: CGFloat = 4

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Button(action: onBack) {
                    Image(systemName: "chevron.backward")
                        .font(.system(size: 22, weight: .semibold))
                        .frame(width: 48, height: 48)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundColor(colors.onSurface)
                .accessibilityLabel("Quay lại")
                Spacer().frame(width: 4)
                Text(title)
                    .appFont(size: 20, weight: .semibold, serif: true)
                    .foregroundColor(colors.onSurface)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer().frame(width: 8)
                TextSizeButtons(textSize: textSize, onTextSizeChange: onTextSizeChange, buttonSize: Self.buttonSize,
                                spacing: Self.spacing)
                Spacer().frame(width: Self.spacing)
                ReadingAppearanceButton(size: Self.buttonSize, action: onOpenAppearance)
                if let onOpenContents {
                    Spacer().frame(width: Self.spacing)
                    CircleIconButton(size: Self.buttonSize, action: onOpenContents) {
                        Image(systemName: "list.bullet").font(.system(size: 20, weight: .semibold))
                    }
                    .accessibilityLabel("Mục lục")
                }
            }
            .padding(.leading, 4)
            .padding(.trailing, 8)
            .frame(minHeight: 52)
            if let progress {
                Button {
                    onOpenContents?()
                } label: {
                    Text(progressLabel(progress))
                        .appFont(.titleSmall)
                        .foregroundColor(colors.primary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                .disabled(onOpenContents == nil)
                // Thẳng hàng với tên bài: lề 4 + nút quay lại 48 + khoảng cách 4.
                .padding(.leading, 56)
                .padding(.trailing, 16)
                .padding(.bottom, 4)
                RoundProgress(progress: progress.fraction)
                    .padding(.horizontal, 16)
                    .padding(.top, 2)
                    .padding(.bottom, 6)
            }
        }
    }

    private func progressLabel(_ progress: ReadingProgressBar) -> String {
        var first = "Đã tụng \(percentLabel(progress.fraction))"
        if let minutes = progress.minutesLeft { first += " · còn \(approxDurationLabel(minutes))" }
        let part = progress.partTitle?.trimmingCharacters(in: .whitespaces)
        return [first, part?.nonEmpty].compactMap { $0 }.joined(separator: " · ")
    }
}

/// Hai nút A−/A+ đổi cỡ chữ, dùng chung cho màn hình đọc và lời kinh chạy ở màn hình đang phát.
struct TextSizeButtons: View {
    let textSize: Double
    let onTextSizeChange: (Double) -> Void
    var buttonSize: CGFloat = 48
    var spacing: CGFloat = 8
    var background: Color?
    var foreground: Color?

    var body: some View {
        HStack(spacing: spacing) {
            // Chữ "A" là biểu tượng trong nút tròn cỡ cố định: không to theo cỡ chữ, kẻo tràn ra mép nút.
            CircleIconButton(size: buttonSize, enabled: textSize > minReadingTextSize, background: background,
                             foreground: foreground, action: { onTextSizeChange(textSize - readingTextSizeStep) }) {
                Text("A−").font(.system(size: 16, weight: .bold))
            }
            .accessibilityLabel("Thu nhỏ chữ")
            CircleIconButton(size: buttonSize, enabled: textSize < maxReadingTextSize, background: background,
                             foreground: foreground, action: { onTextSizeChange(textSize + readingTextSizeStep) }) {
                Text("A+").font(.system(size: 21, weight: .bold))
            }
            .accessibilityLabel("Phóng to chữ")
        }
    }
}

// MARK: - Các dòng

/// Tên khung cuộn chứa các dòng, để đo vị trí các dòng và hàng chữ đang đọc trong khung.
private let readingSpace = "reading-lines"
/// Mốc đặt ở hàng chữ đang đọc, để cuộn tới.
private let readingRowAnchor = "reading-row"

/// Vị trí (trong khung cuộn) của các dòng đang dựng, để biết các dòng đang thấy.
private struct LineFramesKey: PreferenceKey {
    static let defaultValue: [Int: ClosedRange<CGFloat>] = [:]

    static func reduce(value: inout [Int: ClosedRange<CGFloat>], nextValue: () -> [Int: ClosedRange<CGFloat>]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

/// Hàng chữ đang đọc: thuộc dòng nào, cách đầu dòng bao xa, và đang nằm ở đâu trong khung cuộn.
struct ReadingRowInfo: Equatable {
    let line: Int
    let offset: CGFloat
    let top: CGFloat
}

private struct ReadingRowKey: PreferenceKey {
    static let defaultValue: ReadingRowInfo? = nil

    static func reduce(value: inout ReadingRowInfo?, nextValue: () -> ReadingRowInfo?) {
        value = nextValue() ?? value
    }
}

/// Chiều cao phần đã đọc của dòng đang đọc.
private struct ReadPartHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// Nhớ hàng chữ đang đọc lần trước, không làm màn hình vẽ lại: chỉ cuộn khi chữ sang hàng mới, không khi người đọc cuộn.
final class ReadingRowTracker {
    private var line = -1
    private var offset: CGFloat = -1

    /// Hàng chữ đang đọc vừa đổi (sang dòng khác, hay xuống hàng trong dòng).
    func moved(_ info: ReadingRowInfo) -> Bool {
        guard info.line != line || abs(info.offset - offset) > 1 else { return false }
        line = info.line
        offset = info.offset
        return true
    }
}

/**
 Dòng dài (văn xuôi, chữ to) có thể cao hơn khung: chữ vừa xuống hàng mới trong dòng mà hàng đó đã quá nửa khung (phần
 dưới có thể bị các nút che) thì cuộn cho hàng đó lên lại khoảng một phần ba khung.
 */
private func followReadingRow(_ info: ReadingRowInfo?, tracker: ReadingRowTracker, height: CGFloat,
                              proxy: ScrollViewProxy) {
    guard let info, tracker.moved(info), info.offset > 0, info.top > height / 2 else { return }
    withAnimation(.easeInOut(duration: 0.35)) {
        proxy.scrollTo(readingRowAnchor, anchor: UnitPoint(x: 0.5, y: 0.33))
    }
}

/**
 Các dòng của bài đọc: dòng đang đọc tô sáng và tự cuộn lên khoảng một phần ba khung, để vẫn thấy vài dòng kế tiếp.
 Dùng chung cho màn hình đọc và lời kinh chạy theo tiếng tụng ở màn hình đang phát.

 - onSelectLine: chạm vào một dòng; nil thì các dòng không bấm được
 - onMarkClick: chạm vào một đoạn được đánh dấu trong dòng; nil thì các đoạn đó không bấm được
 */
struct ReadingLinesList<Header: View, BelowLine: View>: View {
    let lines: [ReadingLine]
    let position: ReadPosition?
    let textSize: Double
    let appearance: ReadingAppearance
    let colors: AppColors
    let textScale: CGFloat
    let onSelectLine: ((Int) -> Void)?
    let onMarkClick: ((String) -> Void)?
    let bottomPadding: CGFloat
    /// Lề hai bên: màn hình đọc chừa 12; lời kinh ở màn hình đang phát đã có lề của màn hình nên không chừa thêm.
    var horizontalPadding: CGFloat = 12
    let jumpToLine: Int?
    let onJumpHandled: () -> Void
    let onVisibleLinesChange: (ClosedRange<Int>) -> Void
    let header: Header
    let belowLine: (Int) -> BelowLine

    @State private var lastVisible: ClosedRange<Int>? = nil
    @State private var rowTracker = ReadingRowTracker()

    var body: some View {
        GeometryReader { outer in
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        header
                        ForEach(lines.indices, id: \.self) { index in
                            row(index)
                        }
                    }
                    .padding(.horizontal, horizontalPadding)
                    .padding(.top, 8)
                    .padding(.bottom, bottomPadding)
                }
                .coordinateSpace(name: readingSpace)
                .onPreferenceChange(LineFramesKey.self) { frames in
                    reportVisible(frames, height: outer.size.height)
                }
                .onPreferenceChange(ReadingRowKey.self) { info in
                    followReadingRow(info, tracker: rowTracker, height: outer.size.height, proxy: proxy)
                }
                .onAppear {
                    if let jumpToLine {
                        proxy.scrollTo(jumpToLine, anchor: .top)
                        onJumpHandled()
                    } else if let line = position?.line {
                        proxy.scrollTo(line, anchor: UnitPoint(x: 0.5, y: 0.33))
                    }
                }
                .onChange(of: jumpToLine) { line in
                    guard let line else { return }
                    proxy.scrollTo(line, anchor: .top)
                    onJumpHandled()
                }
                .onChange(of: position?.line) { line in
                    guard let line else { return }
                    withAnimation(.easeInOut(duration: 0.35)) {
                        proxy.scrollTo(line, anchor: UnitPoint(x: 0.5, y: 0.33))
                    }
                }
            }
        }
    }

    private func row(_ index: Int) -> some View {
        let line = lines[index]
        return VStack(alignment: .leading, spacing: 0) {
            ReadingLineRow(
                line: line,
                afterHeading: index > 0 && lines[index - 1].kind == .heading,
                position: position?.line == index ? position : nil,
                isRead: position.map { index < $0.line } ?? false,
                fontSize: textSize,
                appearance: appearance,
                colors: colors,
                textScale: textScale,
                selectable: onSelectLine != nil,
                marksClickable: onMarkClick != nil,
                onSelect: { onSelectLine?(index) },
                onMarkClick: { key in onMarkClick?(key) }
            )
            .equatable()
            belowLine(index)
        }
        .id(index)
        .background(
            GeometryReader { geometry in
                let frame = geometry.frame(in: .named(readingSpace))
                Color.clear.preference(key: LineFramesKey.self, value: [index: frame.minY...max(frame.minY, frame.maxY)])
            }
        )
    }

    private func reportVisible(_ frames: [Int: ClosedRange<CGFloat>], height: CGFloat) {
        let visible = frames.filter { $0.value.upperBound > 0 && $0.value.lowerBound < height }.keys
        guard let first = visible.min(), let last = visible.max() else { return }
        let range = first...last
        guard range != lastVisible else { return }
        lastVisible = range
        onVisibleLinesChange(range)
    }
}

/**
 Xem từng câu: câu đang tụng thật to, câu trước mờ ở trên, câu kế nhỏ hơn ở dưới; hợp khi đặt máy xa trên bàn thờ. Đổi
 câu thì chữ mờ dần sang câu mới.

 - onTap: chạm vào vùng chữ ("Câu tiếp"); nil thì chạm không làm gì
 */
private struct ReadingSingleLine: View {
    let lines: [ReadingLine]
    let focusLine: Int
    let position: ReadPosition?
    let textSize: Double
    let appearance: ReadingAppearance
    let colors: AppColors
    let textScale: CGFloat
    let onTap: (() -> Void)?
    let onMarkClick: ((String) -> Void)?
    let bottomPadding: CGFloat
    @State private var rowTracker = ReadingRowTracker()

    var body: some View {
        GeometryReader { outer in
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Color.clear.frame(height: 16).id("top")
                        ZStack(alignment: .top) {
                            lineGroup(focusLine)
                                .id(focusLine)
                                .transition(.opacity)
                        }
                        .animation(.easeInOut(duration: 0.2), value: focusLine)
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 8)
                    .padding(.bottom, bottomPadding)
                }
                .coordinateSpace(name: readingSpace)
                .onChange(of: focusLine) { _ in
                    withAnimation { proxy.scrollTo("top", anchor: .top) }
                }
                // Câu dài quá màn hình thì cuộn theo hàng chữ đang đọc.
                .onPreferenceChange(ReadingRowKey.self) { info in
                    followReadingRow(info, tracker: rowTracker, height: outer.size.height, proxy: proxy)
                }
            }
        }
        .modifier(TapToSelect(enabled: onTap != nil, action: { onTap?() }))
    }

    private func lineGroup(_ line: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if line > 0 {
                singleRow(line - 1, scale: 0.85, marks: false).opacity(0.7)
            }
            singleRow(line, scale: 1.35, marks: onTap == nil && onMarkClick != nil)
            if line + 1 < lines.count {
                singleRow(line + 1, scale: 0.95, marks: false).opacity(0.8)
            }
        }
    }

    private func singleRow(_ index: Int, scale: Double, marks: Bool) -> some View {
        ReadingLineRow(
            line: lines[index],
            afterHeading: false,
            position: position?.line == index ? position : nil,
            isRead: position.map { index < $0.line } ?? false,
            fontSize: textSize * scale,
            appearance: appearance,
            colors: colors,
            textScale: textScale,
            selectable: false,
            marksClickable: marks,
            onSelect: {},
            onMarkClick: { key in onMarkClick?(key) }
        )
    }
}

/**
 Một dòng của bài đọc. Khi chữ đang chạy, dòng đang đọc nằm trong một thẻ bo tròn hiện dần ra khi tới câu đó; phần đã
 đọc đổi sang màu nhấn (không đổi độ đậm, để chữ không nhảy hàng), chữ đang tụng có ô màu riêng; dòng đã đọc qua thì mờ
 hẳn đi. Khoảng cách và giãn dòng tăng theo cỡ chữ; chữ đậm, chữ có chân, giãn dòng rộng theo [appearance].

 Mỗi dòng chỉ nhận chỗ đang đọc khi chính nó là dòng đang đọc ([position]), còn lại chỉ biết đã đọc qua chưa
 ([isRead]): chữ chạy sang chữ mới thì chỉ dòng đang đọc vẽ lại, các dòng khác giữ nguyên.
 */
struct ReadingLineRow: View, Equatable {
    let line: ReadingLine
    let afterHeading: Bool
    let position: ReadPosition?
    let isRead: Bool
    /// Cỡ chữ (pt) khi cỡ chữ của app là "Vừa".
    let fontSize: Double
    let appearance: ReadingAppearance
    let colors: AppColors
    let textScale: CGFloat
    let selectable: Bool
    let marksClickable: Bool
    let onSelect: () -> Void
    let onMarkClick: (String) -> Void
    /// Khoảng cách từ đầu dòng tới hàng chữ đang đọc (dòng đang đọc), để câu dài thì cuộn theo hàng đó.
    @State private var rowOffset: CGFloat = 0

    static func == (lhs: ReadingLineRow, rhs: ReadingLineRow) -> Bool {
        lhs.line == rhs.line && lhs.afterHeading == rhs.afterHeading && lhs.position == rhs.position &&
            lhs.isRead == rhs.isRead && lhs.fontSize == rhs.fontSize && lhs.appearance == rhs.appearance &&
            lhs.colors == rhs.colors && lhs.textScale == rhs.textScale && lhs.selectable == rhs.selectable &&
            lhs.marksClickable == rhs.marksClickable
    }

    private var size: CGFloat { CGFloat(fontSize) * textScale }
    private var isCurrent: Bool { position != nil }
    private var darkBackground: Bool { colors.isDark }

    var body: some View {
        content
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: alignment)
            .background(currentLineCard.opacity(isCurrent ? 1 : 0).animation(.easeInOut(duration: 0.3), value: isCurrent))
            .modifier(TapToSelect(enabled: selectable, action: onSelect))
            .allowsHitTesting(selectable || (marksClickable && line.marks.contains { $0.editable }))
            .padding(.top, topSpace)
            .environment(\.openURL, OpenURLAction { url in
                guard url.scheme == markScheme else { return .systemAction }
                onMarkClick(String(url.absoluteString.dropFirst(markScheme.count + 1)))
                return .handled
            })
    }

    @ViewBuilder
    private var content: some View {
        if line.kind == .listItem {
            // Dòng thứ hai trở đi thụt vào thẳng hàng với chữ, không nằm dưới dấu gạch.
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text("–  ").font(lineFont(scale: 1, italic: false)).foregroundColor(baseColor)
                lineText
            }
        } else {
            lineText
        }
    }

    private var lineText: some View {
        styledText
            .lineSpacing(lineGap)
            .multilineTextAlignment(textAlignment)
            .fixedSize(horizontal: false, vertical: true)
            .background(alignment: .topLeading) { readingRowProbe }
    }

    /// Khoảng giãn giữa hai hàng chữ: giãn dòng (thường hay rộng) trừ chiều cao vốn có của hàng chữ.
    private var lineGap: CGFloat {
        size * ((appearance.wideSpacing ? wideLineHeightFactor : lineHeightFactor) - 1.2)
    }

    /// Chiều cao một hàng chữ của dòng, chưa kể khoảng giãn dòng.
    private var rowHeight: CGFloat { size * kindScale * 1.2 }

    /**
     Hàng chữ đang đọc của dòng đang đọc: phần đã đọc được dựng lại vô hình, cùng bề ngang và kiểu chữ, nên chiều cao của
     nó cho biết hàng chữ đang đọc cách đầu dòng bao xa. Ở đó đặt một mốc để khung cuộn theo được hàng chữ đang đọc khi
     câu dài hơn cả màn hình (như bản Android).
     */
    @ViewBuilder
    private var readingRowProbe: some View {
        if let position, position.readChars > 0 {
            let readChars = min(position.readChars, line.text.length)
            ZStack(alignment: .topLeading) {
                Text(attributedLine(limit: readChars))
                    .font(lineFont(scale: 1, italic: line.kind == .note))
                    .lineSpacing(lineGap)
                    .multilineTextAlignment(textAlignment)
                    .fixedSize(horizontal: false, vertical: true)
                    .hidden()
                    .background(
                        GeometryReader { geometry in
                            Color.clear.preference(key: ReadPartHeightKey.self, value: geometry.size.height)
                        }
                    )
                VStack(spacing: 0) {
                    Color.clear.frame(width: 1, height: rowOffset)
                    Color.clear
                        .frame(width: 1, height: 1)
                        .id(readingRowAnchor)
                        .background(
                            GeometryReader { geometry in
                                Color.clear.preference(
                                    key: ReadingRowKey.self,
                                    value: ReadingRowInfo(line: position.line, offset: rowOffset,
                                                          top: geometry.frame(in: .named(readingSpace)).minY)
                                )
                            }
                        )
                }
            }
            .onPreferenceChange(ReadPartHeightKey.self) { height in
                let offset = max(0, height - rowHeight)
                if abs(offset - rowOffset) > 0.5 { rowOffset = offset }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// Chữ của dòng, theo từng đoạn: chỗ đã điền, lời nhắc, ghi chú, phần đã đọc, chữ đang tụng; rồi "Lần 2/3" và chuông.
    private var styledText: Text {
        var text = Text(attributedLine())
        if let position, position.rounds > 1 {
            var label = AttributedString(noBreakSpace + noBreakSpace + "Lần\u{00A0}\(position.round)/\(position.rounds)" +
                                         noBreakSpace)
            label.font = makeFont(size: size * roundLabelScale, weight: .bold, serif: appearance.serif)
            label.foregroundColor = colors.primary
            label.backgroundColor = colors.primary.opacity(0.15)
            text = text + Text(label)
        }
        // Tiếng chuông ở cuối dòng, thay cho dấu "O" trong sách kinh; khoảng trắng không ngắt để chuông không bị rớt
        // xuống đứng một mình ở dòng dưới.
        if line.bells > 0 {
            text = text + Text(noBreakSpace)
            for _ in 0..<line.bells {
                text = text + Text(Image(systemName: "bell")).foregroundColor(colors.onSurfaceVariant)
            }
        }
        return text.font(lineFont(scale: 1, italic: line.kind == .note))
    }

    /**
     Lời của dòng thành chữ nhiều kiểu, cắt theo vị trí UTF-16 của ghi chú, chỗ đánh dấu và phần đã đọc; [limit] thì chỉ
     lấy tới vị trí đó (phần đã đọc).
     */
    private func attributedLine(limit: Int? = nil) -> AttributedString {
        let length = line.text.length
        let readChars = position.map { $0.readChars > 0 ? min($0.readChars, length) : 0 } ?? 0
        let currentWordStart: Int
        if let position, readChars > 0, position.currentWordStart >= 0 {
            currentWordStart = min(position.currentWordStart, length)
        } else {
            currentWordStart = -1
        }
        var cuts = Set([0, length, readChars])
        if currentWordStart >= 0 { cuts.insert(currentWordStart) }
        for note in line.notes {
            cuts.insert(note.lowerBound.clamped(0, length))
            cuts.insert(note.upperBound.clamped(0, length))
        }
        for mark in line.marks {
            cuts.insert(mark.range.lowerBound.clamped(0, length))
            cuts.insert(mark.range.upperBound.clamped(0, length))
        }
        let points = cuts.sorted()
        var result = AttributedString()
        for (start, end) in zip(points, points.dropFirst()) where end > start {
            if let limit, end > limit { break }
            result += segment(start, end, readChars: readChars, currentWordStart: currentWordStart)
        }
        return result
    }

    private func segment(_ start: Int, _ end: Int, readChars: Int, currentWordStart: Int) -> AttributedString {
        let inNote = line.notes.contains { $0.lowerBound <= start && end <= $0.upperBound }
        let mark = line.marks.first { $0.range.lowerBound <= start && end <= $0.range.upperBound }
        let isReadPart = end <= readChars
        let isCurrentWord = currentWordStart >= 0 && start >= currentWordStart && end <= readChars
        var piece = line.text.utf16Substring(start, end)
        // Ghi chú như "(3 lần)" không bị ngắt xuống hai dòng.
        if inNote { piece = piece.replacingOccurrences(of: " ", with: noBreakSpace) }
        var part = AttributedString(piece)
        var color = baseColor
        var italic = line.kind == .note
        if let mark {
            italic = italic || mark.prompt
            if !isCurrentWord {
                let background = markBackground(mark.prompt)
                part.backgroundColor = isRead ? background.opacity(markReadOpacity) : background
            }
            if !isRead { color = markColor(mark.prompt) }
            if marksClickable && mark.editable {
                part.link = URL(string: "\(markScheme):\(mark.key)")
            }
        }
        if inNote {
            italic = true
            color = colors.onSurfaceVariant
        }
        if isReadPart { color = colors.primary }
        if isCurrentWord {
            color = colors.onPrimary
            part.backgroundColor = colors.primary
        }
        part.foregroundColor = color
        part.font = lineFont(scale: inNote && line.kind != .note ? 0.85 : 1, italic: italic)
        return part
    }

    // MARK: Kiểu chữ

    private var weight: Font.Weight {
        switch line.kind {
        case .heading: return .bold
        case .invocation: return appearance.bold ? .bold : .semibold
        default: return appearance.bold ? .semibold : .regular
        }
    }

    private var kindScale: CGFloat {
        switch line.kind {
        case .heading: return 0.9
        case .note: return 0.85
        default: return 1
        }
    }

    private func lineFont(scale: CGFloat, italic: Bool) -> Font {
        makeFont(size: size * kindScale * scale, weight: weight, serif: appearance.serif, italic: italic)
    }

    private var textAlignment: TextAlignment {
        switch line.kind {
        case .heading, .invocation, .note: return .center
        default: return .leading
        }
    }

    private var alignment: Alignment {
        textAlignment == .center ? .center : .leading
    }

    private var baseColor: Color {
        if isRead {
            // Câu đã tụng mờ hẳn đi, để mắt tìm ngay câu đang tụng; nền sáng thì mờ ít hơn.
            return colors.onSurfaceVariant.opacity(darkBackground ? readOpacityDark : readOpacityLight)
        }
        switch line.kind {
        case .heading: return colors.secondary
        // Câu niệm đang tụng: phần chưa tụng màu chữ thường, để chữ đã tụng (màu nhấn) hiện rõ từng chữ.
        case .invocation: return isCurrent ? colors.onSurface : colors.primary
        case .note: return colors.onSurfaceVariant
        default: return colors.onSurface
        }
    }

    private func markBackground(_ prompt: Bool) -> Color {
        if !prompt { return colors.secondaryContainer }
        return darkBackground ? promptDark : promptLight
    }

    private func markColor(_ prompt: Bool) -> Color {
        if !prompt { return colors.onSecondaryContainer }
        return darkBackground ? onPromptDark : onPromptLight
    }

    /// Tiêu đề cách xa dòng trên hơn; các dòng tiêu đề liền nhau thì đứng sát nhau thành một khối.
    private var topSpace: CGFloat {
        let factor: CGFloat
        if line.kind != .heading {
            factor = 0.35
        } else if afterHeading {
            factor = 0.2
        } else {
            factor = 1.1
        }
        return size * factor
    }

    /**
     Thẻ của câu đang tụng, theo màu của nền đang chọn: bo tròn; màu nhấn dịu đậm ở bên trái rồi nhạt dần sang phải như
     ánh nến; viền mảnh; một vạch màu nhấn ở mép trái để mắt tìm ngay câu đang tụng.
     */
    private var currentLineCard: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        let fade = colors.primaryContainer.mixed(with: colors.background, 0.6)
        return shape
            .fill(LinearGradient(colors: [colors.primaryContainer, fade], startPoint: .leading, endPoint: .trailing))
            .overlay(alignment: .leading) {
                Rectangle().fill(colors.primary).frame(width: 5)
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(colors.primary.opacity(0.3), lineWidth: 1))
    }
}

/// Chạm cả dòng để chọn dòng đó; chỉ gắn khi chọn được, để chạm vào chỗ đánh dấu trong dòng vẫn mở ô sửa.
private struct TapToSelect: ViewModifier {
    let enabled: Bool
    let action: () -> Void

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled {
            content.contentShape(Rectangle()).onTapGesture(perform: action)
        } else {
            content
        }
    }
}

// MARK: - Các nút cho chữ chạy

/// Đếm ngược trước khi chữ tự chạy: số rất to giữa vùng chữ, trên nền mờ, để người tụng kịp đặt máy, chắp tay.
private struct CountdownOverlay: View {
    let count: Int
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(spacing: 0) {
            Text("Chuẩn bị tụng").appFont(.headlineSmall).foregroundColor(colors.onSurface)
            Text("\(count)").font(.system(size: 96, weight: .bold)).foregroundColor(colors.primary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(colors.background.opacity(0.8))
        .accessibilityElement(children: .combine)
    }
}

/**
 Các nút cho chữ chạy, nổi ở đáy vùng chữ. Chưa chạy hay đang đi từng câu: hai nút to "Tự chạy" (theo nhịp) và "Câu
 tiếp" (tự bấm sang câu theo sức mình), đang đi từng câu thì có thêm nút "Câu trước"; đọc hết bài thì kèm dòng nhắc.
 Vừa chạm sang dòng khác thì có nút "Quay lại chỗ cũ" trong vài giây, phòng khi chạm nhầm.
 */
private struct FollowControls: View {
    let readAlong: ReadAlongUiState
    let verb: String
    let onTogglePace: () -> Void
    let onStep: () -> Void
    let onStepBack: () -> Void
    let onUndoJump: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(spacing: 10) {
            if readAlong.canUndoJump {
                Button(action: onUndoJump) {
                    IconLabel(systemImage: "arrow.uturn.backward", title: "Quay lại chỗ cũ", style: .titleMedium, iconSize: 20)
                }
                .appStyle(.tonal, minHeight: 52)
                .shadow(color: .black.opacity(0.15), radius: 3, y: 2)
            }
            // Đang tự chạy: hàng nút nằm sát đáy màn hình, dưới vùng chữ (PacingBar).
            if !readAlong.pacing {
                if readAlong.finished {
                    Text("Đã \(verb) hết bài. Bấm nút để \(verb) lại từ đầu.")
                        .appFont(.bodyLarge)
                        .foregroundColor(colors.onSecondaryContainer)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(colors.secondaryContainer))
                        .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
                }
                // Chữ to quá thì hai nút không vừa một hàng: nút sau xuống hàng dưới.
                FlowLayout(spacing: 12, lineSpacing: 10, centered: true) {
                    FloatingButton(systemImage: "play.fill", title: "Tự chạy", background: colors.secondaryContainer,
                                   foreground: colors.onSecondaryContainer, action: onTogglePace)
                    HStack(spacing: 8) {
                        if readAlong.stepping {
                            CircleIconButton(size: 56, action: onStepBack) {
                                Image(systemName: "arrow.up").font(.system(size: 22, weight: .semibold))
                            }
                            .shadow(color: .black.opacity(0.15), radius: 3, y: 2)
                            .accessibilityLabel("Câu trước")
                        }
                        FloatingButton(systemImage: "arrow.down", title: "Câu tiếp", background: colors.primaryContainer,
                                       foreground: colors.onPrimaryContainer, action: onStep)
                    }
                }
            }
        }
    }
}

/// Nút nổi to có hình và chữ, như "Tự chạy", "Câu tiếp".
private struct FloatingButton: View {
    let systemImage: String
    let title: String
    let background: Color
    let foreground: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: systemImage).font(.system(size: 22, weight: .semibold))
                Text(title).appFont(.titleMedium)
            }
            .foregroundColor(foreground)
            .padding(.horizontal, 20)
            .frame(minHeight: 56)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(background))
            .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(PressableStyle())
    }
}

/**
 Hàng nút khi chữ đang tự chạy, nằm sát đáy màn hình, dưới vùng chữ (không nổi lên che chữ), to và rõ cho người lớn
 tuổi. Hàng trên chọn nhanh chậm: bốn nấc rộng đều nhau, nấc đang chọn tô màu nhấn. Hàng dưới là nút "Dừng" đỏ son thật
 to, cạnh nút "Chuông" ghi rõ "Đang bật" hay "Đang tắt".
 */
private struct PacingBar: View {
    let pace: ChantPace
    let onStop: () -> Void
    let onPaceChange: (ChantPace) -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(PaceSpeed.allCases, id: \.self) { speed in
                    SpeedChoice(label: speed.label, selected: pace.speed == speed) {
                        var changed = pace
                        changed.speed = speed
                        onPaceChange(changed)
                    }
                }
            }
            .padding(4)
            .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(colors.surfaceContainerHighest))
            HStack(spacing: 8) {
                Button(action: onStop) {
                    HStack(spacing: 8) {
                        Image(systemName: "stop.fill").font(.system(size: 24))
                        Text("Dừng").appFont(size: 20, weight: .bold)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .appStyle(.vermilion, minHeight: 56, fullWidth: true)
                BellToggle(on: pace.bell) { on in
                    var changed = pace
                    changed.bell = on
                    onPaceChange(changed)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(
            UnevenTopRoundedRectangle(radius: 24)
                .fill(colors.surfaceContainerHigh)
                .shadow(color: .black.opacity(0.18), radius: 4, y: -1)
                .ignoresSafeArea(edges: .bottom)
        )
    }
}

/// Hình chữ nhật chỉ bo hai góc trên.
struct UnevenTopRoundedRectangle: Shape {
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let r = min(radius, rect.width / 2, rect.height)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        path.addArc(center: CGPoint(x: rect.minX + r, y: rect.minY + r), radius: r, startAngle: .degrees(180),
                    endAngle: .degrees(270), clockwise: false)
        path.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        path.addArc(center: CGPoint(x: rect.maxX - r, y: rect.minY + r), radius: r, startAngle: .degrees(270),
                    endAngle: .degrees(360), clockwise: false)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// Một nấc nhanh chậm: nấc đang chọn tô màu nhấn, chữ đậm; các nấc khác chữ rõ trên nền rãnh.
private struct SpeedChoice: View {
    let label: String
    let selected: Bool
    let action: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        Button(action: action) {
            Text(label)
                .appFont(.titleMedium, weight: selected ? .bold : .medium)
                .foregroundColor(selected ? colors.onPrimary : colors.onSurface)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .padding(4)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(selected ? colors.primary : .clear))
                .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/**
 Nút bật tắt tiếng chuông, ghi rõ trạng thái để người lớn tuổi khỏi phải đoán: dưới chữ "Chuông" là "Đang bật" hay "Đang
 tắt" chữ đậm. Bật thì nền màu nhấn, hình chuông reo; tắt thì chỉ có viền, chữ xám, hình chuông gạch.
 */
private struct BellToggle: View {
    let on: Bool
    let onToggle: (Bool) -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
        Button {
            onToggle(!on)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: on ? "bell.and.waves.left.and.right.fill" : "bell.slash")
                    .font(.system(size: 24))
                VStack(alignment: .leading, spacing: 0) {
                    Text("Chuông").appFont(.labelLarge)
                    Text(on ? "Đang bật" : "Đang tắt").appFont(.titleMedium, weight: .bold)
                }
            }
            .foregroundColor(on ? colors.onPrimary : colors.onSurfaceVariant)
            .padding(.leading, 14)
            .padding(.trailing, 18)
            .padding(.vertical, 6)
            .frame(minHeight: 56)
            .frame(maxHeight: .infinity)
            .background(shape.fill(on ? colors.primary : .clear))
            .overlay(shape.strokeBorder(on ? .clear : colors.outline, lineWidth: 1.5))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Chuông")
        .accessibilityValue(on ? "Đang bật" : "Đang tắt")
        .accessibilityAddTraits(.isButton)
    }
}
