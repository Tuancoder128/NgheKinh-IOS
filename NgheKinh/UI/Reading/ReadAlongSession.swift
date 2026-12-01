import Combine
import Foundation

struct FollowState: Equatable {
    /// Chữ đang tự chạy theo nhịp (kể cả lúc đếm ngược trước khi chạy).
    var pacing = false
    /// Người tụng đang tự đi từng câu bằng nút "Câu tiếp".
    var stepping = false
    /// Số chữ đã đọc tới.
    var cursor = 0
    /// Đếm ngược trước khi chữ tự chạy (3, 2, 1); nil khi không đếm.
    var countdown: Int?
    /// Vừa chạm sang dòng khác: chỗ cũ để quay lại được trong vài giây; nil khi không có.
    var undoCursor: Int?
    /// Chữ đang tụng khi chữ tự chạy (là chữ cursor - 1 nếu không chạm sang dòng khác); -1 khi không tự chạy.
    var pacedWord = -1

    /// Chữ đang tự chạy: thời gian tụng được tính cho nhật ký công phu.
    var active: Bool { pacing }
    /// Đang tụng theo chữ (tự chạy hay đi từng câu): chỗ đang đọc là chỗ chữ sáng chứ không phải chỗ đang xem.
    var running: Bool { pacing || stepping }
}

/// Trạng thái chữ chạy để hiện trên màn hình đọc (văn khấn, bài tụng).
struct ReadAlongUiState: Equatable {
    /// Chữ đang tự chạy theo nhịp.
    var pacing = false
    /// Người tụng đang tự đi từng câu bằng nút "Câu tiếp".
    var stepping = false
    /// Đếm ngược trước khi chữ tự chạy; nil khi không đếm.
    var countdown: Int?
    /// Vừa chạm sang dòng khác, còn quay lại chỗ cũ được.
    var canUndoJump = false
    /// Chỗ đang đọc; nil khi chữ chưa chạy lần nào.
    var position: ReadPosition?
    /// Đã đọc hết bài.
    var finished = false
}

/// Trạng thái chữ chạy của bài [text]; bài nil (đang tải) thì chưa có chỗ đang đọc.
func readAlongState(_ text: ReadAlongText?, _ follow: FollowState) -> ReadAlongUiState {
    let started = follow.running || follow.cursor > 0
    // Chữ đang tự chạy: sáng tới hết chữ đang tụng, kể cả chữ cuối câu (theo con trỏ thì lúc tụng chữ cuối câu, dòng
    // đã nhảy sang câu sau). Vừa chạm sang dòng khác thì theo con trỏ: dòng mới sáng, chưa đọc chữ nào.
    let pacedWord: Int? = follow.pacing && follow.pacedWord >= 0 && follow.pacedWord == follow.cursor - 1
        ? follow.pacedWord : nil
    var position: ReadPosition?
    if let text, started {
        position = pacedWord.flatMap { text.positionOfWord($0) } ?? text.positionOf(follow.cursor)
    }
    return ReadAlongUiState(
        pacing: follow.pacing,
        stepping: follow.stepping,
        countdown: follow.countdown,
        canUndoJump: follow.undoCursor != nil,
        position: position,
        finished: text.map { !$0.words.isEmpty && follow.cursor >= $0.words.count } ?? false
    )
}

/**
 Cho chữ chạy trong bài, theo một trong hai cách: chữ tự chạy theo nhịp (không cần mạng) kèm tiếng chuông, hoặc người
 tụng tự đi từng câu bằng nút "Câu tiếp" theo sức mình. Dùng chung cho văn khấn và bài tụng.

 - sounds: tiếng chuông
 - text: bài đang mở; nil khi còn đang tải
 */
@MainActor
final class ReadAlongSession: ObservableObject {
    @Published private(set) var state = FollowState()

    private let player: PlayerController
    private let sounds: ChantSounds
    private let text: () -> ReadAlongText?

    private var job: Task<Void, Never>?
    private var jobId = 0
    private var undoJob: Task<Void, Never>?
    private var stepIdleJob: Task<Void, Never>?
    /// Chữ tự chạy tới chữ này thì dừng, sau khi thỉnh xong chuông của câu trước đó; nil khi không hẹn dừng.
    private var stopAtCursor: Int?
    /// Chữ đang tự chạy thì màn hình bị khuất nên đã dừng: màn hình hiện lại thì tụng tiếp ([resumeAfterHidden]).
    private var pausedWhileHidden = false

    /// Đếm ngược 3, 2, 1 trước khi chữ tự chạy, mỗi số một giây.
    private static let countdown = 3
    /// Còn quay lại chỗ cũ được trong chừng này giây sau khi chạm sang dòng khác.
    private static let undoSeconds = 6.0
    /// Lâu chừng này giây không bấm "Câu tiếp" thì thôi đi từng câu.
    private static let stepIdleSeconds = 10.0 * 60

    init(player: PlayerController, sounds: ChantSounds, text: @escaping () -> ReadAlongText?) {
        self.player = player
        self.sounds = sounds
        self.text = text
    }

    /**
     Cho chữ tự chạy theo nhịp: từ đầu câu đang dừng, hay từ dòng đầu màn hình nếu đã cuộn đi chỗ khác; đã chạy hết bài
     thì chạy lại từ đầu. Trước khi chạy, thỉnh một tiếng chuông và đếm ngược 3, 2, 1 để người tụng kịp đặt máy, chắp
     tay. Chữ sáng dần theo nhịp; hết dòng có dấu chuông thì thỉnh chuông, chờ chuông ngân rồi mới chạy tiếp. [pace] được
     đọc lại ở từng chữ, nên đổi nhanh chậm hay tắt chuông là có hiệu lực ngay.
     */
    func startPacing(visibleLines: ClosedRange<Int>?, pace: @escaping () -> ChantPace) {
        guard let text = text(), job == nil else { return }
        // Đang phát kinh thì tạm dừng, để chỉ nghe tiếng chuông theo chữ.
        player.pause()
        stopAtCursor = nil
        pausedWhileHidden = false
        stepIdleJob?.cancel()
        update { state in
            let start = state.stepping
                ? min(state.cursor, text.words.count - 1)
                : Self.startCursor(text, state.cursor, visibleLines)
            state.pacing = true
            state.stepping = false
            state.cursor = text.segmentStart(start)
        }
        jobId += 1
        let id = jobId
        job = Task { [weak self] in
            await self?.runPacing(text, pace: pace)
            guard let self, self.jobId == id else { return }
            self.job = nil
            self.update { state in
                state.pacing = false
                state.countdown = nil
                state.pacedWord = -1
            }
        }
    }

    private func runPacing(_ text: ReadAlongText, pace: () -> ChantPace) async {
        if pace().bell { sounds.bell() }
        for count in stride(from: Self.countdown, through: 1, by: -1) {
            update { $0.countdown = count }
            guard await pause(1) else { return }
        }
        update { $0.countdown = nil }
        while !Task.isCancelled {
            let index = state.cursor
            if index >= text.words.count { break }
            let settings = pace()
            update { state in
                state.cursor = index + 1
                state.pacedWord = index
            }
            guard await pause(text.beatsAfter(index, breath: settings.speed.breath) / settings.speed.wordsPerSecond) else {
                return
            }
            // Người tụng chạm sang dòng khác trong lúc chờ thì thôi, không thỉnh chuông của dòng cũ.
            let bells = state.cursor == index + 1 ? text.bellsAfter(index) : 0
            if settings.bell && bells > 0 {
                for ring in 0..<bells {
                    sounds.bell()
                    guard await pause(ring < bells - 1 ? bellGapSeconds : bellRingSeconds) else { return }
                }
            }
            if state.cursor == stopAtCursor { break }
        }
    }

    /// Chờ [seconds] giây; false khi việc đang chạy bị huỷ.
    private func pause(_ seconds: Double) async -> Bool {
        try? await Task.sleep(nanoseconds: UInt64(max(seconds, 0) * 1_000_000_000))
        return !Task.isCancelled
    }

    /// Thôi cho chữ tự chạy.
    func stop() {
        cancelPacing()
    }

    private func cancelPacing() {
        guard let running = job else { return }
        running.cancel()
        job = nil
        update { state in
            state.pacing = false
            state.countdown = nil
            state.pacedWord = -1
        }
    }

    /**
     Màn hình đọc bị khuất (ẩn xuống nền, chuyển sang app khác, tắt màn hình, có cuộc gọi): chữ đang tự chạy, kể cả lúc
     đếm ngược, thì dừng ngay và thôi thỉnh chuông, chờ mở lại mới tụng tiếp ([resumeAfterHidden]). Đã tới cuối buổi tụng
     hôm nay (đang thỉnh chuông câu cuối, xem [stopAt]) thì chỉ dừng, mở lại không chạy sang phần ngày mai.
     */
    func pauseWhileHidden() {
        guard job != nil else { return }
        pausedWhileHidden = stopAtCursor == nil
        cancelPacing()
    }

    /**
     Mở lại sau khi màn hình đọc bị khuất, chữ đã dừng vì bị khuất. [onTop]: màn hình này đang hiện trên cùng thì tụng
     tiếp từ đầu câu đang dở (dù người đọc đã cuộn đi đâu), có thỉnh chuông và đếm ngược 3, 2, 1 như khi bấm "Tự chạy".
     Màn hình khác che lên thì không chạy, không thỉnh chuông: chữ đứng ở câu đó, bấm "Tự chạy" là tụng tiếp.
     */
    func resumeAfterHidden(onTop: Bool, pace: @escaping () -> ChantPace) {
        guard pausedWhileHidden else { return }
        if onTop {
            startPacing(visibleLines: nil, pace: pace)
        } else {
            pausedWhileHidden = false
        }
    }

    /**
     Người tụng bấm "Câu tiếp": lần đầu thì câu đang dở, hay dòng đầu màn hình nếu đã cuộn đi chỗ khác, sáng lên để tụng;
     các lần sau thì sang câu kế. Đi qua dòng có dấu chuông thì thỉnh chuông (nếu bật chuông), không phải chờ chuông ngân
     mới bấm tiếp được. Câu "(3 lần)" phải bấm đủ ba lần.
     */
    func step(visibleLines: ClosedRange<Int>?, pace: ChantPace) {
        guard let text = text(), !text.words.isEmpty else { return }
        cancelPacing()
        stopAtCursor = nil
        let current = state
        if !current.stepping {
            // Đang phát kinh thì tạm dừng, để chỉ nghe giọng mình tụng.
            player.pause()
            update { state in
                state.stepping = true
                state.cursor = text.segmentStart(Self.startCursor(text, state.cursor, visibleLines))
            }
        } else {
            let next = text.nextSegmentStart(current.cursor)
            let bells = text.bellsAfter(next - 1)
            if pace.bell && bells > 0 && next > current.cursor { ringBells(bells) }
            update { state in
                state.cursor = next
                state.stepping = next < text.words.count
            }
        }
        keepSteppingAwhile()
    }

    /// Người tụng bấm "Câu trước": quay lại câu ngay trước câu đang sáng.
    func stepBack() {
        guard let text = text() else { return }
        if !state.stepping && state.cursor < text.words.count { return }
        update { state in
            state.stepping = true
            state.cursor = text.previousSegmentStart(state.cursor)
        }
        keepSteppingAwhile()
    }

    /**
     Hẹn chữ tự chạy dừng khi chạy tới chữ thứ [cursor], sau khi thỉnh xong chuông của câu ngay trước đó (như ở cuối buổi
     tụng hôm nay); nil thì thôi hẹn. Bắt đầu chạy lại, hay chạm sang dòng khác, thì hẹn cũ bỏ.
     */
    func stopAt(_ cursor: Int?) {
        stopAtCursor = cursor
    }

    /// Hết buổi tụng hôm nay khi đang đi từng câu: thôi đi từng câu, chữ đứng ở chỗ đó.
    func stopStepping() {
        stepIdleJob?.cancel()
        update { $0.stepping = false }
    }

    /**
     Người dùng chạm vào một dòng: chữ chạy tiếp từ đầu dòng đó. [undoable]: đang tự chạy hay đi từng câu thì có thể là
     chạm nhầm, nên nhớ chỗ cũ vài giây để quay lại được ([undoJump]); chọn trong mục lục thì không cần.
     */
    func selectLine(_ line: Int, undoable: Bool = true) {
        guard let text = text() else { return }
        stopAtCursor = nil
        let previous = state
        let target = text.firstWordOf(line)
        if target == previous.cursor { return }
        let canUndo = undoable && previous.running
        update { state in
            state.cursor = target
            state.undoCursor = canUndo ? previous.cursor : nil
        }
        undoJob?.cancel()
        if canUndo {
            undoJob = Task { [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(Self.undoSeconds * 1_000_000_000))
                guard !Task.isCancelled else { return }
                self?.update { $0.undoCursor = nil }
            }
        }
        if previous.stepping { keepSteppingAwhile() }
    }

    /// Quay lại chỗ đang tụng trước khi chạm nhầm sang dòng khác.
    func undoJump() {
        undoJob?.cancel()
        update { state in
            guard let undo = state.undoCursor else { return }
            state.cursor = undo
            state.undoCursor = nil
        }
    }

    /// Thỉnh [bells] tiếng chuông liền nhau, không chặn người tụng bấm tiếp.
    private func ringBells(_ bells: Int) {
        Task { [weak self] in
            for ring in 0..<bells {
                self?.sounds.bell()
                if ring < bells - 1 {
                    try? await Task.sleep(nanoseconds: UInt64(bellGapSeconds * 1_000_000_000))
                }
            }
        }
    }

    /// Lâu không bấm "Câu tiếp" thì thôi đi từng câu: trình phát nhỏ hiện lại.
    private func keepSteppingAwhile() {
        stepIdleJob?.cancel()
        guard state.stepping else { return }
        stepIdleJob = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(Self.stepIdleSeconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.update { $0.stepping = false }
        }
    }

    /// Đổi trạng thái một lần (một lần báo cho giao diện).
    private func update(_ change: (inout FollowState) -> Void) {
        var next = state
        change(&next)
        if next != state { state = next }
    }

    /**
     Chỗ bắt đầu chạy: chỗ đang dừng, hay từ đầu nếu đã hết bài; chỗ đó không nằm trong [visibleLines] (người đọc đã cuộn
     tới chỗ khác) thì từ dòng đầu tiên đang thấy.
     */
    private static func startCursor(_ text: ReadAlongText, _ cursor: Int, _ visibleLines: ClosedRange<Int>?) -> Int {
        let from = cursor >= text.words.count ? 0 : cursor
        if let visibleLines, let line = text.positionOf(from)?.line, !visibleLines.contains(line) {
            return text.firstWordOf(visibleLines.lowerBound)
        }
        return from
    }
}
