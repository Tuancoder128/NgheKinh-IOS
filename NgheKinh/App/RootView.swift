import SwiftUI
import UIKit

/// Chiều cao các thanh ở đáy (thẻ báo mạng, thanh phát nhỏ, thanh điều hướng), để thông báo nổi lên trên chúng.
private struct BottomBarsHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

/**
 Khung của cả app (như AppRoot của bản Android): tab đang chọn và các màn hình con, các thanh ở đáy (thẻ báo mạng,
 thanh phát nhỏ, thanh điều hướng), màn hình đang phát mở đè lên tất cả, thông báo ngắn, thẻ "Nghe tiếp từ…", và màn
 chờ lúc mở app khi danh mục kinh chưa đọc xong.
 */
struct RootView: View {
    private let container: AppContainer
    @ObservedObject private var router: Router
    @ObservedObject private var catalog: CatalogStore
    @ObservedObject private var userData: UserDataStore
    @ObservedObject private var player: PlayerController
    @ObservedObject private var messages: UserMessageQueue
    @ObservedObject private var chanting: ChantingState
    @StateObject private var model: AppModel

    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase

    @State private var bottomBarsHeight: CGFloat = 0
    @State private var loadingVisible = true
    @State private var loadingContentOpacity = 1.0

    init(container: AppContainer) {
        self.container = container
        _router = ObservedObject(wrappedValue: container.router)
        _catalog = ObservedObject(wrappedValue: container.catalog)
        _userData = ObservedObject(wrappedValue: container.userData)
        _player = ObservedObject(wrappedValue: container.player)
        _messages = ObservedObject(wrappedValue: container.messages)
        _chanting = ObservedObject(wrappedValue: container.chanting)
        _model = StateObject(wrappedValue: AppModel(container: container))
    }

    /**
     Giao diện tối. "Theo máy" thì hỏi thẳng cài đặt của máy (không theo cửa sổ app), vì lúc mở màn hình đang phát cửa
     sổ app được đặt tối để giờ, pin trên thanh trạng thái hiện màu sáng trên nền tối của màn hình đó.
     */
    private var isDark: Bool {
        switch userData.themeMode {
        case .system:
            _ = systemScheme
            return UIScreen.main.traitCollection.userInterfaceStyle == .dark
        case .light: return false
        case .dark: return true
        }
    }

    /// Màn hình đang phát luôn nền tối: thanh trạng thái chữ sáng, kể cả khi đang dùng giao diện Sáng.
    private var preferredScheme: ColorScheme? {
        if showPlayer { return .dark }
        switch userData.themeMode {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    private var showPlayer: Bool { router.playerOpen && player.nowPlaying.hasMedia }

    var body: some View {
        let colors = isDark ? AppColors.dark : AppColors.light
        ZStack {
            NavigationStack(path: $router.path) {
                tabRoot
                    .hideSystemNavigationBar()
                    .navigationDestination(for: Route.self) { route in
                        destination(route).hideSystemNavigationBar()
                    }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { bottomBars(colors) }
            .accessibilityHidden(showPlayer)

            if showPlayer {
                PlayerScreen(onClose: { router.closePlayer() })
                    .transition(.move(edge: .bottom))
                    .zIndex(1)
            }

            snackbar.zIndex(2)
            resumeToast.zIndex(3)

            // Màn chờ lúc mở app, tới khi đọc xong danh mục kinh: lá và chữ mờ đi trước, rồi nền mờ theo.
            if loadingVisible {
                AppLoadingScreen(contentOpacity: loadingContentOpacity)
                    .transition(.opacity)
                    .zIndex(4)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: showPlayer)
        .onPreferenceChange(BottomBarsHeightKey.self) { bottomBarsHeight = $0 }
        .environment(\.appColors, colors)
        .environment(\.textScale, combinedTextScale(userData.appTextSize, dynamicTypeSize))
        .environmentObject(container)
        .environmentObject(router)
        .environmentObject(catalog)
        .environmentObject(userData)
        .environmentObject(player)
        .environmentObject(messages)
        .environmentObject(container.network)
        .environmentObject(container.chantLengths)
        .environmentObject(chanting)
        .tint(colors.primary)
        .preferredColorScheme(preferredScheme)
        .task { await model.start() }
        .onAppear {
            if catalog.isLoaded { loadingVisible = false }
        }
        .onChange(of: catalog.isLoaded) { loaded in
            if loaded { hideLoading() }
        }
        .onChange(of: scenePhase) { phase in
            // Ra khỏi app: hẹn lại lời nhắc cho đúng bài đang tụng dở.
            if phase == .background { container.reminders.reschedule() }
        }
    }

    // MARK: - Màn hình

    @ViewBuilder
    private var tabRoot: some View {
        switch router.tab {
        case .home: HomeScreen()
        case .search: SearchScreen()
        case .library: LibraryScreen()
        case .settings: SettingsScreen()
        }
    }

    @ViewBuilder
    private func destination(_ route: Route) -> some View {
        switch route {
        case .category(let id): CategoryScreen(categoryId: id)
        case .youTubePlaylist(let id): YouTubePlaylistScreen(playlistId: id)
        case .spotlight(let id): SpotlightScreen(spotlightId: id)
        case .biography(let id): BiographyScreen(biographyId: id)
        case .prayer(let id): PrayerScreen(prayerId: id, route: route)
        case .chant(let id, let resume): ChantScreen(chantId: id, resume: resume, route: route)
        }
    }

    // MARK: - Các thanh ở đáy

    private func bottomBars(_ colors: AppColors) -> some View {
        let reading = router.isReading
        let mini = player.nowPlaying.miniPlayerState(catalog.catalog)
        return VStack(spacing: 0) {
            // Mất mạng thì báo ngay trên thanh phát nhỏ. Màn tụng, văn khấn không cần mạng nên không báo.
            if let notice = model.networkNotice, !reading {
                NetworkBanner(notice: notice, onClose: { model.closeOfflineNotice() })
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            // Đang tụng thì ẩn trình phát nhỏ cho khỏi bấm nhầm; dừng tụng thì nó hiện lại.
            if let mini, !(reading && chanting.active) {
                MiniPlayer(
                    state: mini,
                    clock: player.clock,
                    onOpen: { router.openPlayer() },
                    onTogglePlay: { player.togglePlayPause() },
                    onNext: { player.skipNext() },
                    onClose: { player.close() }
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            if !reading {
                BottomNavBar(selected: router.tab, onSelect: { router.select($0) })
                    .padding(.horizontal, 10)
                    .padding(.top, 4)
                    .padding(.bottom, 8)
            }
        }
        // Màn tụng, văn khấn: thanh phát nhỏ nằm trên nền trơn, nền trang trí không lộ ra quanh thanh.
        .background {
            if reading { colors.background.ignoresSafeArea() }
        }
        .background(
            GeometryReader { geometry in
                Color.clear.preference(key: BottomBarsHeightKey.self, value: geometry.size.height)
            }
        )
        .animation(.easeInOut(duration: 0.25), value: model.networkNotice)
        .animation(.easeInOut(duration: 0.25), value: mini == nil)
    }

    // MARK: - Thông báo

    /// Thông báo ngắn lần lượt từng cái; riêng "Nghe tiếp từ…" có thẻ riêng.
    private var snackbar: some View {
        VStack {
            Spacer()
            if let message = messages.messages.first, !message.isResumed {
                SnackbarView(
                    text: message.displayText,
                    actionLabel: message.actionLabel,
                    onAction: {
                        model.onMessageAction(message)
                        model.onMessageShown(message.id)
                    },
                    onDismiss: { model.onMessageShown(message.id) }
                )
                .id(message.id)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: message.id) {
                    let seconds: UInt64 = message.showsLong ? 10 : 4
                    try? await Task.sleep(nanoseconds: seconds * 1_000_000_000)
                    if !Task.isCancelled { model.onMessageShown(message.id) }
                }
            }
        }
        .padding(.bottom, showPlayer ? 24 : bottomBarsHeight + 12)
        .animation(.easeInOut(duration: 0.25), value: messages.messages.first?.id)
    }

    /**
     Thẻ "Nghe tiếp từ…" hiện 10 giây rồi tự tắt. Trên màn đang phát thì nằm ở trên, để không che nút phát và thanh công
     cụ ở dưới; màn khác thì nằm trên thanh phát nhỏ.
     */
    private var resumeToast: some View {
        let notice = model.resumeNotice(messages.messages, catalog: catalog.catalog, nowPlaying: player.nowPlaying)
        return VStack(spacing: 0) {
            if !showPlayer { Spacer() }
            ResumeToast(
                notice: notice,
                fromTop: showPlayer,
                onRestart: { shown in
                    if let message = messages.messages.first(where: { $0.id == shown.messageId }) {
                        model.onMessageAction(message)
                    }
                    model.onMessageShown(shown.messageId)
                },
                onDismiss: { shown in model.onMessageShown(shown.messageId) }
            )
            if showPlayer { Spacer() }
        }
        .padding(.top, showPlayer ? 76 : 0)
        .padding(.bottom, showPlayer ? 0 : bottomBarsHeight + 12)
    }

    private func hideLoading() {
        withAnimation(.easeOut(duration: 0.2)) { loadingContentOpacity = 0 }
        withAnimation(.easeOut(duration: 0.3).delay(0.2)) { loadingVisible = false }
    }
}

extension View {
    /// Nền sau các màn hình chính: màu nền trơn, ánh sáng ấm nhẹ và hoa sen nét mảnh ngay trên các thanh ở đáy.
    func screenBackdrop() -> some View {
        background(AppBackdrop())
    }
}
