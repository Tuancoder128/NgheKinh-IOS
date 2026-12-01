import Combine
import Foundation

/**
 Độ dài một bài tụng để ước thời gian tụng theo nhịp người tụng chọn.

 - words: số chữ cần tụng, tính cả các câu phải lặp như "(3 lần)"
 - restBeats: tổng số nhịp nghỉ thêm ở dấu câu, cuối dòng, sang phần
 - bellSeconds: tổng số giây thỉnh chuông
 */
struct ChantLength: Codable, Equatable {
    let words: Int
    let restBeats: Double
    let bellSeconds: Double

    /// Số phút tụng cả bài theo nhịp [pace].
    func minutes(_ pace: ChantPace) -> Double {
        chantSeconds(words: words, restBeats: restBeats, bellSeconds: bellSeconds, pace: pace) / 60
    }
}

/**
 Độ dài từng bài tụng, để ghi thời gian tụng ước tính trên thẻ bài; và tên phần (quyển, phẩm…) của từng dòng, để thẻ
 "Tụng tiếp" ở Trang chủ ghi đang tụng tới phần nào.

 Phải chia dòng cả bộ kinh mới đếm được, nên làm ở luồng nền rồi lưu kết quả vào một file nhỏ: các lần mở sau chỉ đọc
 lại file đó. Cài bản mới (lời kinh hay cách chia dòng có thể đã đổi) thì đếm lại.
 */
@MainActor
final class ChantLengths: ObservableObject {
    /// Mã bài tụng -> độ dài bài; bài chưa đếm xong thì chưa có.
    @Published private(set) var lengths: [String: ChantLength] = [:]
    /// Mã bài tụng -> tên phần chứa từng dòng; bài chưa chia dòng xong thì chưa có.
    @Published private(set) var partTitles: [String: [String?]] = [:]

    private let chantLines: ChantLines
    private var subscription: AnyCancellable?
    private var work: Task<Void, Never>?
    private var saved: [String: SavedChant]?

    init(chantLines: ChantLines) {
        self.chantLines = chantLines
    }

    /// Mã bài tụng -> số phút tụng cả bài theo nhịp [pace]; bài chưa đếm xong thì chưa có.
    func minutes(_ pace: ChantPace) -> [String: Double] {
        lengths.mapValues { $0.minutes(pace) }
    }

    /// Đếm độ dài các bài mỗi khi danh mục đổi (gọi một lần lúc mở).
    func start(catalog: CatalogStore) {
        guard subscription == nil else { return }
        subscription = catalog.$catalog.sink { [weak self] catalog in
            guard let self else { return }
            let previous = self.work
            self.work = Task { [weak self] in
                await previous?.value
                await self?.measureAll(catalog)
            }
        }
    }

    private func measureAll(_ catalog: Catalog) async {
        // Lời gắn với audio hiện ở màn hình đang phát, không có thẻ bài riêng.
        let chants = catalog.standaloneChants
        let pending = chants.filter { lengths[$0.id] == nil }
        if pending.isEmpty { return }
        let stamp = Self.installStamp()
        if saved == nil { saved = await Task.detached { Self.readSaved(stamp) }.value }
        let known = saved ?? [:]
        var missing: [Chant] = []
        for chant in pending {
            if let entry = known[chant.id], entry.textKey == chant.textKey {
                partTitles[chant.id] = entry.partTitles()
                lengths[chant.id] = entry.length
            } else {
                missing.append(chant)
            }
        }
        for chant in missing { await measure(chant) }
        if !missing.isEmpty, let stamp { save(stamp, chants) }
    }

    /// Chia dòng và đếm chữ bài [chant], như màn hình tụng sẽ làm.
    private func measure(_ chant: Chant) async {
        guard let lines = await chantLines.lines(of: chant) else { return }
        let measured = await Task.detached(priority: .utility) { () -> (ChantLength, [String?]) in
            // Như màn hình tụng: sách không ghi dấu chuông thì tự thỉnh chuông.
            let withBells = !lines.isEmpty && !lines.contains { $0.bells > 0 } ? lines.withDefaultBells() : lines
            let reading = ReadAlongText(lines: withBells, expandRepeats: true, spokenWordsOf: { $0.chantedWords() })
            let length = ChantLength(words: reading.words.count, restBeats: reading.totalRestBeats,
                                     bellSeconds: reading.totalBellSeconds)
            return (length, reading.lines.partTitles())
        }.value
        partTitles[chant.id] = measured.1
        lengths[chant.id] = measured.0
    }

    /// Lần cài này: cài bản mới, kể cả cài lại bản đang thử, thì số đã lưu bỏ đi. nil khi không đọc được.
    private nonisolated static func installStamp() -> String? {
        guard let executable = Bundle.main.executableURL,
              let attributes = try? FileManager.default.attributesOfItem(atPath: executable.path),
              let date = attributes[.modificationDate] as? Date else { return nil }
        let version = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""
        return "\(version)-\(Int64(date.timeIntervalSince1970))"
    }

    private nonisolated static var fileURL: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("chant-lengths.json")
    }

    /// Số đã lưu ở lần cài này, theo mã bài; rỗng khi chưa có, file hỏng hay là của lần cài trước.
    private nonisolated static func readSaved(_ stamp: String?) -> [String: SavedChant] {
        guard let stamp, let data = try? Data(contentsOf: fileURL),
              let saved = try? JSONDecoder().decode(SavedLengths.self, from: data), saved.stamp == stamp else { return [:] }
        return Dictionary(saved.chants.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
    }

    /// Lưu độ dài, tên phần của các bài [chants] đã đếm xong.
    private func save(_ stamp: String, _ chants: [Chant]) {
        let entries: [SavedChant] = chants.compactMap { chant in
            guard let length = lengths[chant.id], let titles = partTitles[chant.id], let textKey = chant.textKey else {
                return nil
            }
            return SavedChant(id: chant.id, textKey: textKey, words: length.words, restBeats: length.restBeats,
                              bellSeconds: length.bellSeconds, lineCount: titles.count, parts: toParts(titles))
        }
        let data = SavedLengths(stamp: stamp, chants: entries)
        saved = Dictionary(entries.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        Task.detached(priority: .utility) {
            if let encoded = try? JSONEncoder().encode(data) {
                try? encoded.write(to: Self.fileURL, options: .atomic)
            }
        }
    }
}

/// Độ dài, tên phần các bài tụng đã đếm, lưu trong file; [stamp] là lần cài lúc đếm.
private struct SavedLengths: Codable {
    let stamp: String
    let chants: [SavedChant]
}

/// Độ dài và tên phần một bài tụng đã đếm; [parts] gom các dòng liền nhau cùng tên phần.
private struct SavedChant: Codable {
    let id: String
    let textKey: String
    let words: Int
    let restBeats: Double
    let bellSeconds: Double
    let lineCount: Int
    let parts: [SavedPart]

    var length: ChantLength { ChantLength(words: words, restBeats: restBeats, bellSeconds: bellSeconds) }

    /// Tên phần chứa từng dòng.
    func partTitles() -> [String?] {
        var titles = [String?](repeating: nil, count: lineCount)
        for (index, part) in parts.enumerated() {
            let end = min(index + 1 < parts.count ? parts[index + 1].from : lineCount, lineCount)
            let start = max(part.from, 0)
            if start < end {
                for line in start..<end { titles[line] = part.title }
            }
        }
        return titles
    }
}

/// Các dòng từ dòng [from] tới đầu đoạn kế thuộc phần [title] (nil: phía trên chưa có tiêu đề nào).
private struct SavedPart: Codable {
    let from: Int
    var title: String?
}

/// Gom các dòng liền nhau cùng tên phần thành từng đoạn.
private func toParts(_ titles: [String?]) -> [SavedPart] {
    var parts: [SavedPart] = []
    for (line, title) in titles.enumerated() where line == 0 || title != titles[line - 1] {
        parts.append(SavedPart(from: line, title: title))
    }
    return parts
}
