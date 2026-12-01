import Foundation

/**
 Lời các bài tụng đã chia dòng (chưa điền thông tin người tụng), dùng chung cho màn hình tụng, lời chạy theo audio và
 ChantLengths. Chia dòng một bộ kinh dài (Lương Hoàng Sám gần chín mươi nghìn chữ) tốn thời gian, nên mỗi bài chỉ chia
 một lần rồi nhớ lại vài bài dùng gần nhất. Việc chia dòng chạy ở luồng nền và chạy tới xong dù người dùng rời màn hình.
 */
actor ChantLines {
    /// Nhớ chừng này bài: bài đang tụng và vài bài vừa mở, không giữ cả kho kinh trong bộ nhớ.
    private static let maxRecent = 3

    /// Bài -> việc chia dòng (đang chạy hay đã xong), bài dùng gần nhất ở cuối.
    private var recent: [(key: String, task: Task<[ReadingLine]?, Never>)] = []

    /// Lời bài [chant] đã chia dòng; nil khi bài không có lời hay không đọc được file lời.
    func lines(of chant: Chant) async -> [ReadingLine]? {
        let key = chant.cacheKey
        let task: Task<[ReadingLine]?, Never>
        if let index = recent.firstIndex(where: { $0.key == key }) {
            let entry = recent.remove(at: index)
            recent.append(entry)
            task = entry.task
        } else {
            task = Task.detached(priority: .userInitiated) {
                CatalogStore.loadChantText(chant).map(parseChantText)
            }
            recent.append((key, task))
            if recent.count > Self.maxRecent { recent.removeFirst() }
        }
        let lines = await task.value
        // Không đọc được lời (như file lời thiếu): không nhớ kết quả, lần sau đọc lại.
        if lines == nil { recent.removeAll { $0.key == key && $0.task == task } }
        return lines
    }
}
