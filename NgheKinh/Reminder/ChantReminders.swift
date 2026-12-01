import Foundation
import UserNotifications

/**
 Nhắc tụng kinh bằng thông báo: mỗi ngày đúng giờ đã chọn, và vào ngày rằm, mùng 1, ngày vía (kèm bài kinh hợp ngày).
 iPhone không cho chạy mã lúc tới giờ nhắc, nên hẹn sẵn từng ngày trong 60 ngày tới (mỗi app giữ được tối đa 64 lời nhắc
 chờ), mỗi ngày một lời nhắc đã soạn sẵn (ngày đặc biệt, bài đang tụng dở); mỗi lần mở lại, ra khỏi app thì hẹn lại.
 */
@MainActor
final class ChantReminders {
    private static let daysAhead = 60
    private static let identifierPrefix = "nhac-tung-kinh-"
    /// Khoá trong thông báo: mã bài tụng cần mở khi chạm vào.
    static let chantIdKey = "chantId"

    private let userData: UserDataStore
    private let catalog: CatalogStore
    private var work: Task<Void, Never>?

    init(userData: UserDataStore, catalog: CatalogStore) {
        self.userData = userData
        self.catalog = catalog
    }

    /// Xin quyền hiện thông báo (chỉ hỏi một lần; người dùng đã chọn thì không hỏi nữa).
    func requestPermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        case .denied:
            return false
        default:
            return true
        }
    }

    /// Đã được phép hiện thông báo.
    func isAllowed() async -> Bool {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        return status == .authorized || status == .provisional || status == .ephemeral
    }

    /// Hẹn lại theo cài đặt đã lưu (khi mở, khi đổi cài đặt nhắc, khi tụng dở bài khác).
    func reschedule() {
        let previous = work
        work = Task { [weak self] in
            await previous?.value
            await self?.scheduleAll()
        }
    }

    private func scheduleAll() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(
            withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(Self.identifierPrefix) }
        )
        let settings = userData.reminder
        guard settings.enabled, await isAllowed() else { return }
        let loaded = await catalog.ensureLoaded()
        let chants = Dictionary(loaded.standaloneChants.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        // Bài đang tụng dở gần nhất (chỗ tụng dở lưu theo thứ tự mới nhất trước).
        let inProgress = userData.chantProgress.entries.first { chants[$0.key] != nil }
        let now = Date()
        let today = LocalDate.today()
        for offset in 0..<Self.daysAhead {
            let date = today.plusDays(offset)
            var components = DateComponents()
            components.year = date.year
            components.month = date.month
            components.day = date.day
            components.hour = settings.hour
            components.minute = settings.minute
            guard let fireDate = Calendar.current.date(from: components), fireDate > now else { continue }
            let special = settings.specialDays ? specialDayOf(date) : nil
            if special == nil && !settings.daily { continue }
            let suggested = special?.chantId.flatMap { chants[$0] }
            let chant = suggested ?? inProgress.flatMap { chants[$0.key] }
            let body: String
            if let suggested {
                body = "Cùng tụng \(suggested.title)."
            } else if let chant, let inProgress {
                body = "Tụng tiếp \(chant.title), đã tụng \(percentLabel(inProgress.value.fraction))."
            } else {
                body = "Chạm vào đây để tụng kinh, niệm Phật."
            }
            let content = UNMutableNotificationContent()
            content.title = special?.title ?? "Đến giờ tụng kinh"
            content.body = body
            content.sound = .default
            if let id = chant?.id { content.userInfo = [Self.chantIdKey: id] }
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(identifier: Self.identifierPrefix + date.description, content: content,
                                                trigger: trigger)
            try? await center.add(request)
        }
    }
}
