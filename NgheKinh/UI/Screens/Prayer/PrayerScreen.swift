import Combine
import SwiftUI

/**
 Một điều cầu nguyện, chọn bằng nút ở văn khấn có chỗ "nguyện được …".

 - label: tên ngắn trên nút, như "Tài lộc"; cũng là chữ lưu lại cho lần sau
 - phrase: câu cầu đọc trong bài, ngay sau "nguyện được"
 */
struct PrayerWish: Equatable {
    let label: String
    let phrase: String
}

/**
 Các điều cầu nguyện hay dùng, theo thứ tự đọc trong bài. Câu cầu theo tinh thần nhà Phật: cầu an cho cả thân lẫn tâm,
 làm ăn chân chính và biết sẻ chia, đem tài sức giúp đời, tiêu trừ nghiệp chướng, tăng trưởng phước huệ.
 */
let prayerWishes = [
    PrayerWish(label: "Bình an", phrase: "gia đạo bình an, thân tâm an lạc"),
    PrayerWish(label: "Sức khỏe", phrase: "sức khỏe dồi dào, bách bệnh tiêu trừ"),
    PrayerWish(label: "Tài lộc", phrase: "làm ăn chân chính, tài lộc đủ đầy, biết sẻ chia giúp người"),
    PrayerWish(label: "Công danh", phrase: "công danh thuận lợi, sự nghiệp vững bền, đem tài sức giúp đời"),
    PrayerWish(label: "Giải hạn", phrase: "tiêu tai giải hạn, nghiệp chướng tiêu trừ"),
    PrayerWish(label: "Học hành", phrase: "trí tuệ sáng suốt, học hành tấn tới"),
    PrayerWish(label: "Tu tập", phrase: "vững tâm tu tập, phước huệ tăng trưởng"),
]

/// Chưa chọn điều cầu nguyện nào thì cầu bình an.
private let defaultWishes = [prayerWishes[0].label]

extension PrayerProfile {
    /**
     Thông tin điền vào văn khấn ngày [date]: ngày âm lịch, tên, năm sinh, nơi ở, nơi đến lễ, và câu cầu của các điều
     cầu nguyện đang chọn (theo thứ tự các nút; chưa chọn gì thì cầu bình an).
     */
    func toPrayerFill(date: LocalDate) -> PrayerFill {
        let chosen = prayerWishes.filter { wishes.contains($0.label) }
        let list = chosen.isEmpty ? Array(prayerWishes.prefix(1)) : chosen
        return PrayerFill(date: lunarDateLabel(date), name: name, address: address,
                          wishes: list.map(\.phrase).joined(separator: ", "), shrine: shrine, birthYear: birthYear)
    }
}

/// "Nam mô…" là câu niệm, "(…)" là ghi chú, "– …" hoặc "- …" là một ý liệt kê.
private func prayerLine(_ paragraph: String) -> ReadingLine {
    if paragraph.range(of: "Nam mô", options: [.caseInsensitive, .anchored]) != nil {
        return ReadingLine(paragraph, .invocation)
    }
    if paragraph.hasPrefix("(") && paragraph.hasSuffix(")") { return ReadingLine(paragraph, .note) }
    if paragraph.hasPrefix("– ") || paragraph.hasPrefix("- ") {
        return ReadingLine(String(paragraph.dropFirst(2)).trimmingCharacters(in: .whitespaces), .listItem)
    }
    return ReadingLine(paragraph, .body)
}

/**
 Bài khấn đã chia dòng, đã điền ngày âm lịch, tên, nơi ở… (xem fillPrayerBlanks), kèm các chữ cần đọc để chữ tự chạy;
 dòng ghi chú như "(3 lạy)" không đọc. Văn khấn không ghi chỗ thỉnh chuông, nên khi tự chạy thì thỉnh như bài tụng không
 có dấu chuông: sau mỗi câu "Nam mô…" và ba tiếng cuối bài.
 */
final class PrayerContent {
    let prayer: Prayer
    let reading: ReadAlongText
    /// Các chỗ trống bài có (tên, nơi ở, điều cầu nguyện…), theo PrayerBlank.rawValue.
    let blanks: Set<String>
    /// Dòng có điều cầu nguyện ("nguyện được …"): các nút chọn điều cầu nguyện hiện ngay dưới; nil khi không có.
    let wishLine: Int?

    init(prayer: Prayer, fill: PrayerFill) {
        self.prayer = prayer
        let filled = prayer.paragraphs.map { prayerLine($0).fillPrayerBlanks(fill) }.withDefaultBells()
        reading = ReadAlongText(lines: filled) { line in
            // Ghi chú trong ngoặc sau câu niệm, như "(3 lạy)", cũng không đọc.
            switch line.kind {
            case .note: return []
            case .invocation: return spokenWords(line.text.components(separatedBy: "(").first ?? line.text)
            default: return spokenWords(line.units)
            }
        }
        blanks = Set(reading.lines.flatMap { line in line.marks.map(\.key) })
        wishLine = reading.lines.firstIndex { line in line.marks.contains { $0.key == PrayerBlank.wish.rawValue } }
    }
}

/// Đọc một bài văn khấn: lời đã điền, chữ chạy, điều cầu nguyện và thông tin người khấn.
@MainActor
final class PrayerModel: ObservableObject {
    let prayerId: String
    private let container: AppContainer

    @Published private(set) var content: PrayerContent?
    /// Không có bài này trong danh mục.
    @Published private(set) var missing = false

    let textSize: ReadingTextSize
    private(set) lazy var session = ReadAlongSession(
        player: container.player,
        sounds: container.chantSounds,
        text: { [weak self] in self?.content?.reading }
    )
    private lazy var timer = PracticeTimer(userData: container.userData) { [weak self] in
        self?.session.state.active ?? false
    }
    /// Các dòng đang thấy trên màn hình, để bấm tự chạy là chạy từ chỗ người đọc đang xem.
    private var visibleLines: ClosedRange<Int>?
    private var subscriptions = Set<AnyCancellable>()

    private var userData: UserDataStore { container.userData }

    init(prayerId: String, container: AppContainer) {
        self.prayerId = prayerId
        self.container = container
        textSize = ReadingTextSize(userData: container.userData)
        // Tạo sẵn tiếng chuông để bấm "Tự chạy" là có tiếng ngay.
        container.chantSounds.prepare()
        session.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &subscriptions)
        textSize.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &subscriptions)
        // Điền lại bài mỗi khi người dùng ghi tên, nơi ở, chọn điều cầu nguyện.
        container.catalog.$catalog
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.rebuild() }
            .store(in: &subscriptions)
        container.userData.$prayerProfile
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.rebuild() }
            .store(in: &subscriptions)
    }

    private func rebuild() {
        guard let prayer = container.catalog.catalog.prayerById[prayerId] else {
            missing = container.catalog.isLoaded
            return
        }
        missing = false
        content = PrayerContent(prayer: prayer, fill: userData.prayerProfile.toPrayerFill(date: .today()))
    }

    // MARK: - Trạng thái cho giao diện

    var prayer: Prayer? { content?.prayer ?? container.catalog.catalog.prayerById[prayerId] }

    /// nil khi danh mục đang tải.
    var lines: [ReadingLine]? {
        if let content { return content.reading.lines }
        return missing ? [] : nil
    }

    var readAlong: ReadAlongUiState { readAlongState(content?.reading, session.state) }

    /// Hiện thẻ hỏi tên ở đầu bài: bài có chỗ xưng tên, app chưa có tên và người dùng chưa bấm "Để sau".
    var askName: Bool {
        guard let content else { return false }
        let profile = userData.prayerProfile
        return content.blanks.contains(PrayerBlank.name.rawValue) && profile.name.isEmpty && !profile.askDismissed
    }

    /// Điều cầu nguyện đang chọn; chưa chọn gì thì là bình an.
    var wishes: [String] { userData.prayerProfile.wishes.isEmpty ? defaultWishes : userData.prayerProfile.wishes }

    /// Bài còn ô vàng (chỗ tự nói), để nhắc chạm vào đó cho app nhớ.
    var hasPrompts: Bool { content?.reading.lines.contains { line in line.marks.contains { $0.prompt } } ?? false }

    // MARK: - Lệnh từ giao diện

    func setTextSize(_ size: Double) { textSize.set(size) }

    func setAppearance(_ appearance: ReadingAppearance) { userData.setReadingAppearance(appearance) }

    func onVisibleLinesChange(_ lines: ClosedRange<Int>) {
        timer.onActivity()
        visibleLines = lines
    }

    /// Màn hình văn khấn hiện ra: bắt đầu đếm thời gian đọc cho nhật ký công phu.
    func onScreenShown() { timer.start() }

    /// Màn hình văn khấn khuất: thôi đếm thời gian đọc.
    func onScreenHidden() { timer.stop() }

    /// Ẩn xuống nền, tắt màn hình, có cuộc gọi: chữ đang tự chạy thì dừng ở câu đang đọc, thôi thỉnh chuông.
    func pauseWhileHidden() { session.pauseWhileHidden() }

    /// Mở lại màn hình văn khấn: chữ đã dừng vì bị khuất thì chạy tiếp từ đầu câu đó, sau tiếng chuông và đếm ngược.
    func resumeAfterHidden(onTop: Bool) {
        session.resumeAfterHidden(onTop: onTop) { [weak self] in self?.userData.chantPace ?? ChantPace() }
    }

    /// Bật, tắt chữ tự chạy theo nhịp, từ đầu câu đang dừng hay dòng đầu màn hình.
    func togglePacing() {
        if session.state.pacing {
            session.stop()
        } else {
            session.startPacing(visibleLines: visibleLines) { [weak self] in self?.userData.chantPace ?? ChantPace() }
        }
    }

    /// "Câu tiếp": bắt đầu đi từng câu từ câu đang dở (hay dòng đầu màn hình), hay sang câu kế.
    func stepNext() {
        session.step(visibleLines: visibleLines, pace: userData.chantPace)
        timer.onActivity()
    }

    /// "Câu trước" khi đang đi từng câu.
    func stepBack() {
        session.stepBack()
        timer.onActivity()
    }

    func undoJump() { session.undoJump() }

    func setPace(_ pace: ChantPace) { userData.setChantPace(pace) }

    func selectLine(_ line: Int) { session.selectLine(line) }

    /// Ghi (hay xoá, khi rỗng) một ô của người khấn: họ tên, nơi ở, nơi đến lễ.
    func setProfileField(_ field: PrayerBlank, _ value: String) {
        userData.updatePrayerProfile { $0.with(field, value) }
    }

    /**
     Chọn hay bỏ một điều cầu nguyện; bỏ hết thì lại là bình an. Giữ theo thứ tự các nút, để lời khấn đọc xuôi: "nguyện
     được bình an, sức khỏe, tài lộc".
     */
    func toggleWish(_ wish: String) {
        userData.updatePrayerProfile { profile in
            let current = profile.wishes.isEmpty ? defaultWishes : profile.wishes
            let chosen = current.contains(wish) ? current.filter { $0 != wish } : current + [wish]
            var changed = profile
            changed.wishes = prayerWishes.map(\.label).filter { chosen.contains($0) }
            return changed
        }
    }

    /// "Để sau" ở thẻ hỏi tên: thẻ không hiện nữa, ô vàng vẫn còn để ghi tên khi muốn.
    func dismissAskName() {
        userData.updatePrayerProfile { profile in
            var changed = profile
            changed.askDismissed = true
            return changed
        }
    }
}

/**
 Đọc một bài văn khấn với chữ to. Bấm "Tự chạy" để chữ tự chạy theo nhịp, có thỉnh chuông như bài tụng, hoặc "Câu tiếp"
 để tự sang từng câu.

 Người khấn không phải điền gì: app điền sẵn ngày âm lịch hôm nay; họ tên, nơi ở đã ghi thì điền vào, chưa ghi thì là ô
 vàng nhắc tự nói ("tự xưng họ tên mình"); có năm sinh thì đọc ngay sau tên. Chạm vào ô đó (hay bấm "Bắt đầu nói" ở thẻ
 đầu bài) để nói cho app nhớ. Điều cầu nguyện chọn bằng nút ngay dưới câu "nguyện được …", mặc định là bình an.
 */
struct PrayerScreen: View {
    let prayerId: String
    let route: Route
    @EnvironmentObject private var container: AppContainer

    var body: some View {
        PrayerView(container: container, prayerId: prayerId, route: route)
    }
}

private struct PrayerView: View {
    let route: Route
    @StateObject private var model: PrayerModel
    @EnvironmentObject private var userData: UserDataStore
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var player: PlayerController
    @EnvironmentObject private var chanting: ChantingState
    @Environment(\.scenePhase) private var scenePhase
    /// Bảng nói thông tin người khấn đang mở; nil khi bảng đóng.
    @State private var fieldRequest: PrayerFieldRequest?

    init(container: AppContainer, prayerId: String, route: Route) {
        self.route = route
        _model = StateObject(wrappedValue: PrayerModel(prayerId: prayerId, container: container))
    }

    var body: some View {
        let readAlong = model.readAlong
        let wishLine = model.content?.wishLine
        let wishes = model.wishes
        ReadingScreen(
            title: model.prayer?.title ?? "",
            lines: model.lines,
            textSize: model.textSize.value,
            appearance: userData.readingAppearance,
            readAlong: readAlong,
            verb: "đọc",
            pace: userData.chantPace,
            onBack: { router.back() },
            onTextSizeChange: { model.setTextSize($0) },
            onAppearanceChange: { model.setAppearance($0) },
            onTogglePace: { model.togglePacing() },
            onPaceChange: { model.setPace($0) },
            onStep: { model.stepNext() },
            onStepBack: { model.stepBack() },
            onUndoJump: { model.undoJump() },
            onSelectLine: { model.selectLine($0) },
            onVisibleLinesChange: { model.onVisibleLinesChange($0) },
            onMarkClick: { key in
                guard let field = PrayerBlank(rawValue: key), field.editable else { return }
                fieldRequest = .forField(field, guided: false)
            },
            header: { header },
            // Các nút chọn điều cầu nguyện ngay dưới câu "nguyện được …".
            belowLine: { index in
                if index == wishLine {
                    WishChoices(selected: wishes, onToggle: { model.toggleWish($0) })
                }
            },
            aboveControls: { EmptyView() }
        )
        .sheet(item: $fieldRequest) { request in
            PrayerFieldSheet(
                request: request,
                value: { userData.prayerProfile.field($0) },
                onSave: { field, value in model.setProfileField(field, value) },
                onDismiss: { fieldRequest = nil }
            )
        }
        .onAppear {
            model.onScreenShown()
            model.resumeAfterHidden(onTop: true)
        }
        .onDisappear {
            model.onScreenHidden()
            model.pauseWhileHidden()
            chanting.active = false
        }
        .onChange(of: scenePhase) { phase in
            switch phase {
            case .background:
                model.onScreenHidden()
                model.pauseWhileHidden()
            case .active:
                model.onScreenShown()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    let playerVisible = router.playerOpen && player.nowPlaying.hasMedia
                    model.resumeAfterHidden(onTop: router.isOnTop(route, playerVisible: playerVisible))
                }
            default:
                break
            }
        }
        .onChange(of: readAlong.pacing || readAlong.stepping) { active in
            chanting.active = active
        }
    }

    @ViewBuilder
    private var header: some View {
        if let prayer = model.prayer {
            VStack(spacing: 0) {
                PrayerHeader(prayer: prayer, textSize: model.textSize.value,
                             showPromptHint: model.hasPrompts && !model.askName)
                if model.askName {
                    AskNameCard(
                        textSize: model.textSize.value,
                        onSpeak: { fieldRequest = .forField(.name, guided: true) },
                        onLater: { model.dismissAskName() }
                    )
                }
            }
        }
    }
}

/// Tên bài, nơi khấn, ý nghĩa bài, và cách dùng ngắn gọn; [showPromptHint] thì nhắc chạm vào ô vàng để app nhớ.
private struct PrayerHeader: View {
    let prayer: Prayer
    let textSize: Double
    let showPromptHint: Bool
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(spacing: 0) {
            Text(prayer.heading ?? prayer.title)
                .appFont(size: CGFloat(textSize * 1.2), weight: .semibold, serif: true, lineHeight: CGFloat(textSize * 1.6))
                .foregroundColor(colors.onSurface)
                .multilineTextAlignment(.center)
            if let place = prayer.place ?? prayer.occasion {
                Text(place).appFont(.titleMedium).foregroundColor(colors.primary).multilineTextAlignment(.center)
                    .padding(.top, 4)
            }
            if let meaning = prayer.meaning {
                Text(meaning).appFont(.bodyLarge).foregroundColor(colors.onSurface).multilineTextAlignment(.center)
                    .padding(.top, 4)
            }
            Text("Bấm \"Tự chạy\" để chữ tự chạy theo nhịp, hoặc \"Câu tiếp\" để tự sang từng câu. Thỉnh chuông sau mỗi" +
                 " câu \"Nam mô…\" và ba tiếng cuối bài.")
                .appFont(.bodyLarge)
                .foregroundColor(colors.onSurfaceVariant)
                .multilineTextAlignment(.center)
                .padding(.top, 8)
            if showPromptHint {
                Text("Đến chỗ tô vàng, bác tự đọc tên hay nơi ở của mình. Muốn lần sau có sẵn thì chạm vào chỗ đó rồi nói.")
                    .appFont(.bodyLarge)
                    .foregroundColor(colors.onSurfaceVariant)
                    .multilineTextAlignment(.center)
                    .padding(.top, 4)
            }
            Rectangle().fill(colors.outlineVariant).frame(height: 1).padding(.top, 12).padding(.bottom, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 8)
    }
}

/**
 Các nút chọn điều cầu nguyện, ngay dưới câu "nguyện được …": chạm để chọn hay bỏ, câu cầu của điều đó hiện ngay trong
 bài; app nhớ cho lần sau.
 */
private struct WishChoices: View {
    let selected: [String]
    let onToggle: (String) -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Cầu nguyện điều gì? Chạm để chọn, câu cầu hiện ngay trong bài:")
                .appFont(.titleSmall)
                .foregroundColor(colors.onSurfaceVariant)
            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(prayerWishes, id: \.label) { wish in
                    ChoiceChip(label: wish.label, selected: selected.contains(wish.label), minHeight: 48,
                               style: .titleMedium, showsCheck: true) {
                        onToggle(wish.label)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
    }
}
