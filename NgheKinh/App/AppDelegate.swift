import UIKit
import UserNotifications

/**
 Tạo các đối tượng dùng chung lúc mở app, và mở đúng bài tụng khi người dùng chạm vào thông báo nhắc tụng kinh (kể cả
 khi app chưa mở).
 */
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    @MainActor private(set) lazy var container = AppContainer()

    @MainActor
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        _ = container
        return true
    }

    /// Đang mở app mà tới giờ nhắc thì vẫn hiện lời nhắc.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    /// Chạm vào lời nhắc: mở bài tụng ghi trong lời nhắc (bài hợp ngày, hay bài đang tụng dở).
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        guard let chantId = response.notification.request.content.userInfo["chantId"] as? String else { return }
        await MainActor.run {
            self.container.router.openChant(chantId)
        }
    }
}
