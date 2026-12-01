import Foundation

/// Kiểu hiển thị một dòng của bài đọc (văn khấn, bài tụng).
enum ReadingLineKind: Equatable {
    /// Tiêu đề một phần của bài tụng, như "1. Nguyện hương": căn giữa, chữ đậm; không đọc thành tiếng.
    case heading
    /// Câu niệm "Nam mô…": căn giữa, nổi bật.
    case invocation
    /// Ghi chú trong ngoặc như "(3 lạy)": căn giữa, chữ nghiêng nhỏ hơn; không đọc thành tiếng.
    case note
    /// Một ý liệt kê; dấu gạch đầu dòng do giao diện vẽ.
    case listItem
    case body
}

/**
 Một đoạn được đánh dấu trong dòng (vị trí UTF-16 trong text): chỗ đã điền thông tin, hay lời nhắc người đọc tự nói
 ([prompt]). [key] cho biết là chỗ nào; [editable] thì chạm vào là mở ô sửa đúng chỗ đó.
 */
struct LineMark: Equatable {
    let range: Range<Int>
    let prompt: Bool
    let key: String
    var editable = false
}

/**
 Một dòng của bài đọc.

 - bells: số tiếng chuông ở cuối dòng (dấu "O" trong sách kinh)
 - notes: các đoạn ghi chú trong dòng như "(3 lần)", tính theo vị trí UTF-16 trong text
 - repeats: số lần tụng câu này theo ghi chú như "(3 lần)"; 1 khi không ghi
 - marks: các đoạn được đánh dấu, như chỗ đã điền tên người khấn
 */
struct ReadingLine: Equatable {
    var text: String {
        didSet { units = Array(text.utf16) }
    }
    /// Các đơn vị UTF-16 của [text], để xét ký tự theo vị trí cho nhanh.
    private(set) var units: [UInt16]
    var kind: ReadingLineKind
    var bells: Int = 0
    var notes: [Range<Int>] = []
    var repeats: Int = 1
    var marks: [LineMark] = []

    init(
        _ text: String,
        _ kind: ReadingLineKind,
        bells: Int = 0,
        notes: [Range<Int>] = [],
        repeats: Int = 1,
        marks: [LineMark] = []
    ) {
        self.text = text
        units = Array(text.utf16)
        self.kind = kind
        self.bells = bells
        self.notes = notes
        self.repeats = repeats
        self.marks = marks
    }

    static func == (lhs: ReadingLine, rhs: ReadingLine) -> Bool {
        lhs.kind == rhs.kind && lhs.bells == rhs.bells && lhs.repeats == rhs.repeats && lhs.notes == rhs.notes &&
            lhs.marks == rhs.marks && lhs.text == rhs.text
    }
}

/**
 Dòng đang đọc và số ký tự (UTF-16) đầu dòng đã đọc xong.

 - round: đang tụng lần thứ mấy (từ 1) của câu phải tụng [rounds] lần
 - currentWordStart: vị trí ký tự đầu của chữ đang tụng; -1 khi chưa đọc chữ nào của dòng
 */
struct ReadPosition: Equatable {
    let line: Int
    let readChars: Int
    var round: Int = 1
    var rounds: Int = 1
    var currentWordStart: Int = -1
}

/// Giữa hai tiếng chuông liền nhau ("OOO" là ba tiếng), tính bằng giây.
let bellGapSeconds = 1.6

/// Sau tiếng chuông cuối, chờ chuông ngân bớt rồi mới tụng tiếp (giây).
let bellRingSeconds = 3.0

/// Thời gian thỉnh [bells] tiếng chuông liền nhau, gồm cả lúc chờ chuông ngân sau tiếng cuối (giây).
func bellSeconds(_ bells: Int) -> Double {
    bells <= 0 ? 0 : Double(bells - 1) * bellGapSeconds + bellRingSeconds
}

/**
 Thời gian (giây) chữ tự chạy qua [words] chữ theo nhịp [pace]: mỗi chữ một nhịp, cộng [restBeats] nhịp nghỉ thêm ở dấu
 câu, cuối dòng, sang phần (nhân với hệ số nghỉ lấy hơi), cộng [bells] giây thỉnh chuông nếu bật chuông.
 */
func chantSeconds(words: Int, restBeats: Double, bellSeconds bells: Double, pace: ChantPace) -> Double {
    (Double(words) + restBeats * pace.speed.breath) / pace.speed.wordsPerSecond + (pace.bell ? bells : 0)
}

/// Một chữ cần đọc của bài: dòng chứa nó và vị trí UTF-16 trong dòng.
struct ReadWord {
    let line: Int
    let start: Int
    let end: Int
}

/**
 Bài đã chia dòng, kèm các chữ cần đọc thành tiếng của từng dòng để chữ chạy theo (tự chạy theo nhịp, hay theo tiếng
 tụng của audio).

 - expandRepeats: câu có ghi chú lặp như "(3 lần)" được tính đủ số lần: chữ chỉ sang câu sau khi đã tụng đủ. Lời chạy
   theo audio thì không bật, vì không chắc người tụng trong audio lặp đủ số lần.
 */
final class ReadAlongText {
    let lines: [ReadingLine]
    /// Mỗi chữ cần đọc, kèm dòng chứa nó; câu lặp thì chữ của câu có mặt đủ số lần.
    let words: [ReadWord]
    /// Lần tụng thứ mấy (từ 1) của câu chứa từng chữ trong [words].
    private let rounds: [Int]
    private let expandRepeats: Bool
    /// Chữ đầu tiên cần đọc từ mỗi dòng trở đi; phần tử cuối là tổng số chữ.
    private let lineStarts: [Int]
    /// Số nhịp nghỉ thêm cộng dồn của các chữ trước chữ thứ i; phần tử cuối là của cả bài.
    private var restBeatsBefore: [Double] = []
    /// Số giây thỉnh chuông cộng dồn của các chữ trước chữ thứ i; phần tử cuối là của cả bài.
    private var bellSecondsBefore: [Double] = []

    init(lines: [ReadingLine], expandRepeats: Bool = false, spokenWordsOf: (ReadingLine) -> [SpokenWord]) {
        self.lines = lines
        self.expandRepeats = expandRepeats
        let spoken = lines.map(spokenWordsOf)
        var words: [ReadWord] = []
        var rounds: [Int] = []
        for (line, lineWords) in spoken.enumerated() {
            let times = expandRepeats ? max(lines[line].repeats, 1) : 1
            for round in 1...times {
                for word in lineWords {
                    rounds.append(round)
                    words.append(ReadWord(line: line, start: word.start, end: word.end))
                }
            }
        }
        self.words = words
        self.rounds = rounds

        var starts = [Int](repeating: 0, count: lines.count + 1)
        var word = words.count
        for line in stride(from: lines.count, through: 0, by: -1) {
            while word > 0 && words[word - 1].line >= line { word -= 1 }
            starts[line] = word
        }
        lineStarts = starts

        // Bảng cộng dồn tính ngay khi dựng bài, ở luồng dựng bài (bài dài được dựng ở luồng nền).
        var rest = [Double](repeating: 0, count: words.count + 1)
        var bells = [Double](repeating: 0, count: words.count + 1)
        for i in 0..<words.count {
            rest[i + 1] = rest[i] + restBeatsAfter(i)
            bells[i + 1] = bells[i] + bellSeconds(bellsAfter(i))
        }
        restBeatsBefore = rest
        bellSecondsBefore = bells
    }

    private func roundsOf(_ line: Int) -> Int { expandRepeats ? max(lines[line].repeats, 1) : 1 }

    /// Đang đọc dòng chứa chữ kế tiếp; đọc hết bài thì cả dòng cuối coi như đã đọc.
    func positionOf(_ cursor: Int) -> ReadPosition? {
        guard let lastWord = words.last else { return nil }
        if cursor >= words.count {
            return ReadPosition(line: lastWord.line, readChars: Int.max, round: rounds[rounds.count - 1],
                                rounds: roundsOf(lastWord.line))
        }
        let index = max(cursor, 0)
        let line = words[index].line
        // Chữ ngay trước, cùng dòng và cùng lần tụng: đầu dòng tới hết chữ đó đã đọc xong, và đó là chữ đang tụng.
        let previous: ReadWord? = (index - 1 >= 0 && sameSegment(index - 1, index)) ? words[index - 1] : nil
        return ReadPosition(
            line: line,
            readChars: previous?.end ?? 0,
            round: rounds[index],
            rounds: roundsOf(line),
            currentWordStart: previous?.start ?? -1
        )
    }

    /**
     Chỗ đang đọc khi đang tụng chữ thứ [index] (chữ tự chạy): dòng của chữ đó, đã đọc tới hết chữ đó, và đó là chữ
     đang tụng. Khác [positionOf] ở chữ cuối câu: dòng vẫn đứng ở câu đó, chưa nhảy sang câu sau.
     */
    func positionOfWord(_ index: Int) -> ReadPosition? {
        guard index >= 0 && index < words.count else { return nil }
        let word = words[index]
        return ReadPosition(line: word.line, readChars: word.end, round: rounds[index], rounds: roundsOf(word.line),
                            currentWordStart: word.start)
    }

    /// Hai chữ cùng một câu: cùng dòng, cùng lần tụng (câu "(3 lần)" có ba câu).
    private func sameSegment(_ a: Int, _ b: Int) -> Bool {
        words[a].line == words[b].line && rounds[a] == rounds[b]
    }

    /// Chữ đầu tiên của câu (một dòng ở một lần tụng) chứa chữ thứ [index]; hết bài thì là tổng số chữ.
    func segmentStart(_ index: Int) -> Int {
        if index >= words.count { return words.count }
        var start = max(index, 0)
        while start > 0 && sameSegment(start - 1, start) { start -= 1 }
        return start
    }

    /// Chữ đầu tiên của câu kế sau câu chứa chữ thứ [index]; hết bài thì là tổng số chữ.
    func nextSegmentStart(_ index: Int) -> Int {
        if index >= words.count { return words.count }
        var next = max(index, 0) + 1
        while next < words.count && sameSegment(next - 1, next) { next += 1 }
        return next
    }

    /// Chữ đầu tiên của câu ngay trước câu chứa chữ thứ [index]; đầu bài thì 0.
    func previousSegmentStart(_ index: Int) -> Int {
        let current = segmentStart(index)
        return current <= 0 ? 0 : segmentStart(current - 1)
    }

    /// Chữ đầu tiên cần đọc từ dòng [line] trở đi (dòng tiêu đề, ghi chú không có chữ nào để đọc).
    func firstWordOf(_ line: Int) -> Int {
        lineStarts[line.clamped(0, lines.count)]
    }

    /**
     Thời gian dành cho chữ thứ [index] khi chữ tự chạy theo nhịp, tính bằng số nhịp: 1 nhịp cho mỗi chữ; sau dấu phẩy
     nghỉ thêm nửa nhịp; hết câu, hết dòng hay hết một lần tụng thì nghỉ thêm một nhịp; sang phần mới thì nghỉ thêm hai
     nhịp. Phần nghỉ thêm nhân với [breath].
     */
    func beatsAfter(_ index: Int, breath: Double = 1) -> Double {
        1 + restBeatsAfter(index) * breath
    }

    /// Số nhịp nghỉ thêm ngay sau chữ thứ [index] (ngoài một nhịp của chính chữ đó).
    private func restBeatsAfter(_ index: Int) -> Double {
        guard index >= 0 && index < words.count else { return 0 }
        let word = words[index]
        let line = word.line
        let nextLine: Int? = index + 1 < words.count ? words[index + 1].line : nil
        let units = lines[line].units
        var i = word.end
        while i < units.count && CharClass.isWhitespace(units[i]) { i += 1 }
        let after: UInt16? = i < units.count ? units[i] : nil
        if let nextLine, nextLine > line + 1,
           ((line + 1)..<nextLine).contains(where: { lines[$0].kind == .heading }) {
            return 2
        }
        if nextLine != line || rounds[index + 1] != rounds[index] { return 1 }
        if let after, sentenceEnds.contains(after) { return 1 }
        if let after, clauseEnds.contains(after) { return 0.5 }
        return 0
    }

    /// Tổng số nhịp nghỉ thêm của cả bài.
    var totalRestBeats: Double { restBeatsBefore[words.count] }

    /// Tổng số giây thỉnh chuông của cả bài.
    var totalBellSeconds: Double { bellSecondsBefore[words.count] }

    /// Thời gian (giây) chữ tự chạy từ chữ thứ [from] tới trước chữ thứ [to] theo nhịp [pace].
    func pacedSeconds(_ from: Int, _ to: Int, _ pace: ChantPace) -> Double {
        let start = from.clamped(0, words.count)
        let end = to.clamped(start, words.count)
        return chantSeconds(
            words: end - start,
            restBeats: restBeatsBefore[end] - restBeatsBefore[start],
            bellSeconds: bellSecondsBefore[end] - bellSecondsBefore[start],
            pace: pace
        )
    }

    /// Chữ đầu tiên mà tụng từ chữ thứ [from] tới hết chữ đó thì đủ [seconds] giây; không tới thì chữ cuối.
    func wordAtSeconds(_ from: Int, _ seconds: Double, _ pace: ChantPace) -> Int {
        var low = from.clamped(0, words.count)
        var high = words.count
        while low < high {
            let middle = (low + high) / 2
            if pacedSeconds(from, middle + 1, pace) >= seconds { high = middle } else { low = middle + 1 }
        }
        return min(low, words.count - 1)
    }

    /// Số tiếng chuông thỉnh ngay sau chữ thứ [index]: chữ cuối của dòng có dấu chuông, ở lần tụng cuối.
    func bellsAfter(_ index: Int) -> Int {
        guard index >= 0 && index < words.count else { return 0 }
        let line = words[index].line
        let nextLine: Int? = index + 1 < words.count ? words[index + 1].line : nil
        return nextLine != line ? lines[line].bells : 0
    }
}

private let sentenceEnds: Set<UInt16> = [.of("."), .of("!"), .of("?"), .of("…")]
private let clauseEnds: Set<UInt16> = [.of(","), .of(";"), .of(":")]
