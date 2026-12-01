import Combine
import Foundation

/// Tụng xong tới đâu: hết buổi tụng hôm nay, hay hết cả bài.
enum ChantCompletion: Equatable {
    case session
    case chant
}

/**
 Buổi tụng hôm nay: từ chỗ bắt đầu tụng tới hết dòng [endLine], khoảng [minutes] phút theo nhịp đang chọn.

 - endTitle: tên mục (phẩm, quyển…) chứa dòng cuối
 - endsAtPart: dòng cuối là hết một mục, không dừng giữa chừng
 */
struct ChantSession: Equatable {
    let endLine: Int
    let minutes: Double
    let endTitle: String?
    let endsAtPart: Bool
}

/// Chỗ tụng dở lần trước: dòng, phần đã tụng, tên phần và mấy chữ đầu câu để người tụng nhận ra chỗ cũ.
struct ResumeOffer: Equatable {
    let line: Int
    let fraction: Double
    let partTitle: String?
    let excerpt: String
}

extension PrayerProfile {
    /// Thông tin người tụng điền vào các chỗ trống của lời kinh, tính tuổi theo năm [year].
    func toChantFill(year: Int) -> ChantFill {
        ChantFill(name: name, birthYear: birthYear, address: address, dharmaName: dharmaName, master: master,
                  currentYear: year)
    }
}

/**
 Bài tụng đã chia dòng, đã điền thông tin người tụng vào các chỗ trống ([fill] nil khi bài không có chỗ trống nào), kèm
 các chữ cần tụng để chữ tự chạy; tiêu đề, ghi chú và dấu chuông không tụng. Câu có ghi chú "(3 lần)" phải tụng đủ ba
 lần thì chữ mới sang câu sau. Dựng ở luồng nền rồi chỉ đọc, nên dùng được ở nhiều luồng.
 */
final class ChantContent: @unchecked Sendable {
    let chant: Chant
    let source: Source?
    let fill: ChantFill?
    let reading: ReadAlongText
    /// Sách không ghi dấu chuông nào: app tự thỉnh chuông theo cách tụng thường dùng (xem withDefaultBells).
    let inferredBells: Bool
    /// Bài có chỗ xưng tên người tụng, để hỏi tên ở đầu bài khi chưa có.
    let hasNameBlank: Bool
    /// Tên phần (quyển, phẩm…) chứa từng dòng, viết hoa chữ đầu mỗi tiếng cho dễ đọc.
    let partTitles: [String?]
    let contents: [ContentsEntry]

    private static let excerptWords = 10

    init(chant: Chant, source: Source?, lines parsed: [ReadingLine], fill: ChantFill?) {
        self.chant = chant
        self.source = source
        self.fill = fill
        let lines = fill.map { value in parsed.map { $0.fillChantBlanks(value) } } ?? parsed
        inferredBells = !lines.isEmpty && !lines.contains { $0.bells > 0 }
        hasNameBlank = lines.contains { line in line.marks.contains { $0.key == PrayerBlank.name.rawValue } }
        reading = ReadAlongText(
            lines: inferredBells ? lines.withDefaultBells() : lines,
            expandRepeats: true,
            spokenWordsOf: { $0.chantedWords() }
        )
        var readable: [String: String] = [:]
        partTitles = reading.lines.partTitles().map { title in
            guard let title else { return nil }
            if let known = readable[title] { return known }
            let value = title.readableTitle()
            readable[title] = value
            return value
        }
        contents = reading.contents().map { entry in
            var changed = entry
            changed.title = entry.title.readableTitle()
            return changed
        }
    }

    /**
     Tiến độ khi đang tụng dòng [line], từ chữ [from]: phần đã tụng (theo số chữ, để câu "(3 lần)" ở cuối bài chưa tụng
     xong thì chưa tới 100%), tên phần, và số phút còn lại theo nhịp [pace]; tụng hết bài thì không ghi số phút.
     */
    func progressAt(line: Int, from: Int, pace: ChantPace) -> ReadingProgressBar {
        let total = reading.words.count
        let fraction = total == 0
            ? ReadingProgress(line: line, lineCount: reading.lines.count).fraction
            : Double(from.clamped(0, total)) / Double(total)
        return ReadingProgressBar(
            fraction: fraction,
            partTitle: partTitles.at(line) ?? nil,
            minutesLeft: from < total ? reading.pacedSeconds(from, total, pace) / 60 : nil
        )
    }

    /// Số phút tụng từng mục của mục lục theo nhịp [pace].
    func contentsMinutes(_ pace: ChantPace) -> [Double] {
        contents.map { reading.minutesOf($0, pace) }
    }

    /// Số phút tụng cả bài theo nhịp [pace].
    func totalMinutes(_ pace: ChantPace) -> Double {
        reading.pacedSeconds(0, reading.words.count, pace) / 60
    }

    /// Buổi tụng khoảng [minutes] phút theo nhịp [pace] từ dòng [fromLine]; nil khi không giới hạn số phút hay chưa có lời.
    func session(fromLine: Int, minutes: Int, pace: ChantPace) -> ChantSession? {
        guard minutes > 0, !reading.words.isEmpty else { return nil }
        let end = reading.sessionEnd(contents, fromLine: fromLine, minutes: minutes, pace: pace)
        return ChantSession(
            endLine: end,
            minutes: reading.pacedSeconds(reading.firstWordOf(fromLine), reading.firstWordOf(end + 1), pace) / 60,
            endTitle: contents.last { $0.line <= end }?.title,
            endsAtPart: end == reading.lines.count - 1 || contents.contains { $0.line == end + 1 }
        )
    }

    func resumeOffer(_ saved: ReadingProgress) -> ResumeOffer? {
        let lines = reading.lines
        guard !lines.isEmpty else { return nil }
        // Lời kinh được chia dòng lại sau lần lưu thì số dòng khác đi: tìm lại chỗ dở theo phần đã tụng.
        let rawLine = saved.lineCount == lines.count
            ? saved.line
            : Int((saved.fraction * Double(lines.count - 1)).rounded())
        let line = rawLine.clamped(0, lines.count - 1)
        let words = lines[line].text.split(separator: " ", omittingEmptySubsequences: false)
        let excerpt = words.prefix(Self.excerptWords).joined(separator: " ") + (words.count > Self.excerptWords ? "…" : "")
        return ResumeOffer(
            line: line,
            fraction: ReadingProgress(line: line, lineCount: lines.count).fraction,
            partTitle: partTitles.at(line) ?? nil,
            excerpt: excerpt
        )
    }
}

/// Phần riêng của màn hình tụng, ngoài lời bài và chữ chạy.
private struct ChantScreenState: Equatable {
    /// Các dòng đang thấy trên màn hình; nil khi chưa biết.
    var visibleLines: ClosedRange<Int>?
    /// Chỗ tụng dở đọc được lúc mở bài; nil khi không có.
    var saved: ReadingProgress?
    /// Người tụng đã chọn tụng tiếp hay tụng từ đầu (hoặc đã cho chữ chạy): từ đó mới ghi lại chỗ đang tụng.
    var decided = false
    var jumpToLine: Int?
    /// Dòng bắt đầu buổi tụng hôm nay; nil khi chưa bắt đầu (buổi tụng tính từ dòng đang xem).
    var sessionStart: Int?
    /// Đã tụng hết buổi hôm nay: tụng thêm thì chữ không tự dừng nữa.
    var sessionDone = false
    /// Đang hiện bảng tụng xong (hồi hướng, công phu).
    var completion: ChantCompletion?
}

/// Dòng và số dòng của chỗ đang tụng, để chỉ ghi lại khi chỗ đó đổi.
private struct SavePoint: Equatable {
    let line: Int
    let lineCount: Int
}

/**
 Tụng một bài kinh: lời bài, chữ chạy (tự chạy theo nhịp hay đi từng câu), chỗ tụng dở, buổi tụng hôm nay theo số phút
 đã chọn, và bảng hồi hướng khi tụng xong.

 - resume: mở bài để tụng tiếp ngay chỗ dở lần trước (như bấm thẻ "Tụng tiếp" ở Trang chủ), không hỏi lại
 */
@MainActor
final class ChantModel: ObservableObject {
    let chantId: String
    private let resumeOnOpen: Bool
    private let container: AppContainer

    @Published private(set) var content: ChantContent?
    /// Không có bài này trong danh mục.
    @Published private(set) var missing = false
    @Published private var screen = ChantScreenState()

    let textSize: ReadingTextSize
    private(set) lazy var session = ReadAlongSession(
        player: container.player,
        sounds: container.chantSounds,
        text: { [weak self] in self?.content?.reading }
    )
    private lazy var timer = PracticeTimer(userData: container.userData) { [weak self] in
        self?.session.state.active ?? false
    }

    private var subscriptions = Set<AnyCancellable>()
    private var buildTask: Task<Void, Never>?
    private var parsedKey: String?
    private var parsedLines: [ReadingLine] = []
    private var parsedHasBlanks = false
    private var resumeApplied = false
    private var previousFollow = FollowState()
    private var lastSave: SavePoint?
    private var pendingSave: SavePoint?
    private var saveTask: Task<Void, Never>?
    private var sessionReached = false

    /// Chờ người tụng dừng cuộn, dừng tụng một lúc rồi mới ghi chỗ đang tụng vào máy.
    private static let saveDelay: UInt64 = 800_000_000

    private var userData: UserDataStore { container.userData }

    init(chantId: String, resume: Bool, container: AppContainer) {
        self.chantId = chantId
        resumeOnOpen = resume
        self.container = container
        textSize = ReadingTextSize(userData: container.userData)
        let saved = container.userData.chantProgress[chantId]
        screen.saved = saved
        screen.decided = saved == nil
        container.chantSounds.prepare()

        session.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &subscriptions)
        textSize.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &subscriptions)
        // Nhận sau khi giá trị đã đổi xong, để đổi tiếp trạng thái chữ chạy ở đây không bị ghi đè.
        session.$state
            .receive(on: DispatchQueue.main)
            .sink { [weak self] follow in self?.followChanged(follow) }
            .store(in: &subscriptions)
        container.catalog.$catalog
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.rebuild() }
            .store(in: &subscriptions)
        container.userData.$prayerProfile
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.rebuild() }
            .store(in: &subscriptions)
        Publishers.CombineLatest(container.userData.$dailyChantMinutes, container.userData.$chantPace)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.stateChanged() }
            .store(in: &subscriptions)
    }

    // MARK: - Lời bài

    /// Chia dòng lời bài (một lần), rồi điền thông tin người tụng vào các chỗ trống, ở luồng nền.
    private func rebuild() {
        let catalog = container.catalog.catalog
        guard let chant = catalog.chantById[chantId] else {
            missing = container.catalog.isLoaded
            return
        }
        missing = false
        let source = chant.sourceId.flatMap { catalog.sourceById[$0] }
        let profile = userData.prayerProfile
        buildTask?.cancel()
        buildTask = Task { [weak self] in
            guard let self else { return }
            if self.parsedKey != chant.cacheKey {
                let lines = await self.container.chantLines.lines(of: chant) ?? []
                let hasBlanks = await Task.detached(priority: .userInitiated) {
                    lines.contains { $0.hasChantBlanks }
                }.value
                guard !Task.isCancelled else { return }
                self.parsedKey = chant.cacheKey
                self.parsedLines = lines
                self.parsedHasBlanks = hasBlanks
            }
            // Bài không có chỗ trống nào thì thông tin người tụng đổi cũng không phải dựng lại.
            let fill = self.parsedHasBlanks ? profile.toChantFill(year: LocalDate.today().year) : nil
            if let current = self.content, current.chant == chant, current.fill == fill, current.source == source {
                return
            }
            let lines = self.parsedLines
            let built = await Task.detached(priority: .userInitiated) {
                ChantContent(chant: chant, source: source, lines: lines, fill: fill)
            }.value
            guard !Task.isCancelled else { return }
            self.content = built
            self.contentReady(built)
        }
    }

    private func contentReady(_ content: ChantContent) {
        // Mở từ thẻ "Tụng tiếp" ở Trang chủ: tụng tiếp ngay chỗ dở, không hỏi lại.
        if resumeOnOpen && !resumeApplied, let saved = screen.saved, let offer = content.resumeOffer(saved) {
            resumeApplied = true
            resumeAt(offer.line)
        }
        stateChanged()
    }

    // MARK: - Trạng thái cho giao diện

    var chant: Chant? { content?.chant ?? container.catalog.catalog.chantById[chantId] }

    /// nil khi đang tải; rỗng khi bài chưa có lời (file thiếu hay không đọc được).
    var lines: [ReadingLine]? {
        if let content { return content.reading.lines }
        return missing ? [] : nil
    }

    var readAlong: ReadAlongUiState { readAlongState(content?.reading, session.state) }

    /// Dòng đang tụng (hay đang xem), để đánh dấu mục đang tụng trong mục lục.
    var currentLine: Int {
        guard let content else { return 0 }
        return line(content.reading, session.state)
    }

    /// Phần đã tụng, tên phần đang tụng và số phút còn lại; nil khi bài đang tải.
    var progress: ReadingProgressBar? {
        guard let content else { return nil }
        let follow = session.state
        let reading = content.reading
        let current = line(reading, follow)
        // Tiến độ tính từ chữ đang tụng khi chữ đang chạy, hay khi chỗ dừng là dòng đang tụng; còn không (đã cuộn đi
        // chỗ khác) thì từ đầu dòng đang xem.
        let stopped = follow.cursor > 0 && reading.positionOf(follow.cursor)?.line == current
        let from = follow.running || stopped ? follow.cursor : reading.firstWordOf(current)
        return content.progressAt(line: current, from: from, pace: userData.chantPace)
    }

    /// Chỗ tụng dở lần trước, để hỏi có tụng tiếp không; nil khi không có hoặc người tụng đã chọn.
    var resumeOffer: ResumeOffer? {
        guard !screen.decided, let saved = screen.saved else { return nil }
        return content?.resumeOffer(saved)
    }

    var jumpToLine: Int? { screen.jumpToLine }

    /// Buổi tụng hôm nay; nil khi không giới hạn số phút.
    var chantSession: ChantSession? {
        content?.session(fromLine: screen.sessionStart ?? currentLine, minutes: userData.dailyChantMinutes,
                         pace: userData.chantPace)
    }

    /// Vừa tụng xong (hết buổi hôm nay hay hết bài): hiện bảng hồi hướng và công phu; nil khi chưa xong.
    var completion: ChantCompletion? { screen.completion }

    /// Hiện thẻ hỏi tên ở đầu bài: bài có chỗ xưng tên, chưa có tên và người tụng chưa bấm "Để sau".
    var askName: Bool {
        content?.hasNameBlank == true && userData.prayerProfile.name.isEmpty && !userData.prayerProfile.askDismissed
    }

    /**
     Dòng đang tụng: chữ đang tự chạy hay đang đi từng câu thì là dòng đang sáng; đã dừng mà chỗ dừng còn trên màn hình
     thì vẫn là chỗ dừng (để lần sau tụng tiếp đúng chỗ); còn không (đã cuộn đi chỗ khác) thì là dòng đầu tiên đang thấy.
     */
    private func line(_ reading: ReadAlongText, _ follow: FollowState) -> Int {
        let stopped = follow.running || follow.cursor > 0 ? reading.positionOf(follow.cursor)?.line : nil
        let visible = screen.visibleLines
        if follow.running { return stopped ?? 0 }
        if let stopped, visible.map({ $0.contains(stopped) }) ?? true { return stopped }
        return visible?.lowerBound ?? 0
    }

    /// Dòng chữ sẽ bắt đầu chạy: chỗ đang dừng (hết bài thì từ đầu), hay dòng đầu màn hình nếu đã cuộn đi chỗ khác.
    private func startLine(_ reading: ReadAlongText, _ follow: FollowState) -> Int {
        let cursor = follow.cursor >= reading.words.count ? 0 : follow.cursor
        let line = reading.positionOf(cursor)?.line ?? 0
        if let visible = screen.visibleLines, !visible.contains(line) { return visible.lowerBound }
        return line
    }

    // MARK: - Theo dõi chữ chạy

    private func followChanged(_ follow: FollowState) {
        let previous = previousFollow
        previousFollow = follow
        guard let content else { return }
        stateChanged(follow)
        // Chữ chạy tới hết bài thì báo tụng xong: chữ còn chưa hết bài mà đang chạy.
        let total = content.reading.words.count
        let running = previous.running || follow.running
        if total > 0 && running && previous.cursor < total && follow.cursor >= total {
            complete(.chant)
        }
    }

    /// Có gì đổi (chữ chạy, chỗ đang xem, số phút tụng mỗi ngày): ghi lại chỗ đang tụng, xem đã hết buổi hôm nay chưa.
    private func stateChanged(_ follow: FollowState? = nil) {
        guard let content else { return }
        let follow = follow ?? session.state
        scheduleSave(content, follow)
        checkSessionEnd(content, follow)
    }

    /// Ghi lại chỗ đang tụng khi người tụng dừng tay một lúc; tụng hết bài thì thôi nhớ chỗ dở.
    private func scheduleSave(_ content: ChantContent, _ follow: FollowState) {
        guard screen.decided else { return }
        let reading = content.reading
        let finished = !reading.words.isEmpty && follow.cursor >= reading.words.count
        let point = SavePoint(line: finished ? 0 : line(reading, follow), lineCount: reading.lines.count)
        guard point != lastSave else { return }
        lastSave = point
        pendingSave = point
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: Self.saveDelay)
            guard !Task.isCancelled else { return }
            self?.flushSave()
        }
    }

    /// Ghi ngay chỗ đang tụng đang chờ ghi (như khi rời màn hình).
    func flushSave() {
        saveTask?.cancel()
        saveTask = nil
        guard let point = pendingSave else { return }
        pendingSave = nil
        userData.saveChantProgress(chantId, line: point.line, lineCount: point.lineCount)
    }

    /// Tụng tới hết buổi hôm nay thì chữ thôi chạy và báo xong buổi; chỗ dừng là đầu phần kế tiếp, mai tụng tiếp.
    private func checkSessionEnd(_ content: ChantContent, _ follow: FollowState) {
        var reached = false
        if follow.running, !screen.sessionDone, let start = screen.sessionStart,
           let end = content.session(fromLine: start, minutes: userData.dailyChantMinutes, pace: userData.chantPace)?.endLine {
            reached = end < content.reading.lines.count - 1 && follow.cursor >= content.reading.firstWordOf(end + 1)
        }
        guard reached != sessionReached else { return }
        sessionReached = reached
        guard reached else { return }
        // Tự chạy thì chữ dừng sau khi thỉnh xong chuông của câu cuối buổi; đi từng câu thì thôi đi.
        if follow.pacing { session.stopAt(follow.cursor) } else { session.stopStepping() }
        complete(.session)
    }

    /// Tụng xong (hết buổi hôm nay hay hết bài): hiện bảng hồi hướng và công phu.
    private func complete(_ completion: ChantCompletion) {
        screen.completion = completion
        if completion == .session { screen.sessionDone = true }
    }

    // MARK: - Lệnh từ giao diện

    func setTextSize(_ size: Double) { textSize.set(size) }

    func setAppearance(_ appearance: ReadingAppearance) { userData.setReadingAppearance(appearance) }

    func toggleFavorite() { userData.toggleFavoriteChant(chantId) }

    func onVisibleLinesChange(_ lines: ClosedRange<Int>) {
        timer.onActivity()
        guard screen.visibleLines != lines else { return }
        screen.visibleLines = lines
        stateChanged()
    }

    /// Màn hình tụng hiện ra (mở bài, quay lại app): bắt đầu đếm thời gian tụng cho nhật ký công phu.
    func onScreenShown() { timer.start() }

    /// Màn hình tụng khuất: thôi đếm thời gian tụng, ghi ngay chỗ đang tụng.
    func onScreenHidden() {
        timer.stop()
        flushSave()
    }

    /// Ẩn xuống nền, tắt màn hình, có cuộc gọi: chữ đang tự chạy thì dừng ở câu đang tụng, thôi thỉnh chuông.
    func pauseWhileHidden() { session.pauseWhileHidden() }

    /// Mở lại màn hình tụng: chữ đã dừng vì bị khuất thì tụng tiếp từ đầu câu đó, sau tiếng chuông và đếm ngược.
    func resumeAfterHidden(onTop: Bool) {
        session.resumeAfterHidden(onTop: onTop) { [weak self] in self?.userData.chantPace ?? ChantPace() }
    }

    /// Tụng tiếp chỗ dở lần trước: cuộn tới câu đó, bấm tự chạy là chạy từ câu đó; buổi tụng hôm nay tính từ đó.
    func resume() {
        guard let offer = resumeOffer else { return }
        resumeAt(offer.line)
    }

    private func resumeAt(_ line: Int) {
        screen.decided = true
        screen.jumpToLine = line
        screen.sessionStart = line
        stateChanged()
    }

    /// Tụng từ đầu bài, thôi nhớ chỗ dở lần trước.
    func startOver() {
        screen.decided = true
        screen.sessionStart = 0
        stateChanged()
    }

    func onJumpHandled() { screen.jumpToLine = nil }

    /// Chọn một mục trong mục lục: cuộn tới đó, chữ chạy tiếp (hay bắt đầu chạy) từ đầu mục; buổi tụng tính lại từ đó.
    func jumpTo(_ line: Int) {
        screen.decided = true
        screen.jumpToLine = line
        screen.sessionStart = line
        screen.sessionDone = false
        screen.completion = nil
        session.selectLine(line, undoable: false)
        stateChanged()
    }

    /// Bật, tắt chữ tự chạy theo nhịp, từ đầu câu đang dừng hay dòng đầu màn hình.
    func togglePacing() {
        if session.state.pacing {
            session.stop()
        } else {
            beginChanting()
            session.startPacing(visibleLines: screen.visibleLines) { [weak self] in self?.userData.chantPace ?? ChantPace() }
        }
    }

    /// "Câu tiếp": bắt đầu đi từng câu từ câu đang dở (hay dòng đầu màn hình), hay sang câu kế.
    func stepNext() {
        beginChanting()
        session.step(visibleLines: screen.visibleLines, pace: userData.chantPace)
        timer.onActivity()
    }

    /// "Câu trước" khi đang đi từng câu.
    func stepBack() {
        session.stepBack()
        timer.onActivity()
    }

    /// Quay lại chỗ đang tụng sau khi chạm nhầm sang dòng khác.
    func undoJump() { session.undoJump() }

    /// Người dùng chạm vào một dòng: chữ chạy tiếp từ đầu dòng đó.
    func selectLine(_ line: Int) { session.selectLine(line) }

    func setPace(_ pace: ChantPace) { userData.setChantPace(pace) }

    /// Đổi số phút tụng mỗi ngày; buổi tụng hôm nay vẫn tính từ chỗ đã bắt đầu, và lại tự dừng khi tụng đủ.
    func setDailyMinutes(_ minutes: Int) {
        screen.sessionDone = false
        screen.completion = nil
        userData.setDailyChantMinutes(minutes)
    }

    func dismissCompletion() { screen.completion = nil }

    func setDedication(_ names: String) { userData.setDedication(names) }

    /// Ghi (hay xoá, khi rỗng) một điều về người tụng: họ tên, năm sinh, nơi ở, pháp danh, thầy chủ lễ.
    func setProfileField(_ field: PrayerBlank, _ value: String) {
        userData.updatePrayerProfile { $0.with(field, value) }
    }

    /// "Để sau" ở thẻ hỏi tên: thẻ không hiện nữa, ô vàng vẫn còn để nói khi muốn.
    func dismissAskName() {
        userData.updatePrayerProfile { profile in
            var changed = profile
            changed.askDismissed = true
            return changed
        }
    }

    /**
     Người tụng bắt đầu cho chữ chạy: từ đây ghi lại chỗ đang tụng; lần đầu thì buổi tụng hôm nay bắt đầu ở chỗ chữ bắt
     đầu chạy (chỗ đang dừng, hay dòng đầu màn hình nếu đã cuộn đi chỗ khác).
     */
    private func beginChanting() {
        let follow = session.state
        if screen.sessionStart == nil, let reading = content?.reading {
            screen.sessionStart = startLine(reading, follow)
        }
        screen.decided = true
        screen.completion = nil
    }
}
