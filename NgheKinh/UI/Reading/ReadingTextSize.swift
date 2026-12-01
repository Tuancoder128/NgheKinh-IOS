import Foundation

/// Cỡ chữ đọc văn khấn, bài tụng (pt): nhỏ nhất, lớn nhất, và mỗi lần bấm A−/A+.
let minReadingTextSize: Double = 16
let maxReadingTextSize: Double = 44
let readingTextSizeStep: Double = 2

/**
 Cỡ chữ đọc, dùng chung cho các màn hình đọc và lời kinh chạy ở màn hình đang phát: chỉnh là hiện ngay, còn lưu vào
 máy thì chờ người dùng dừng tay một lúc (chụm tay làm cỡ chữ đổi liên tục).
 */
@MainActor
final class ReadingTextSize: ObservableObject {
    @Published private(set) var value: Double

    private let userData: UserDataStore
    private var saveTask: Task<Void, Never>?

    init(userData: UserDataStore) {
        self.userData = userData
        value = userData.readingTextSize.clamped(minReadingTextSize, maxReadingTextSize)
    }

    func set(_ size: Double) {
        let clamped = size.clamped(minReadingTextSize, maxReadingTextSize)
        guard clamped != value else { return }
        value = clamped
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard !Task.isCancelled, let self else { return }
            self.userData.setReadingTextSize(clamped)
        }
    }
}
