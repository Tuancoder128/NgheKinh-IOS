import SwiftUI

/// "Đang nghe dở" chỉ hiện chừng này bài mới nghe nhất; bài cũ hơn vẫn có ở "Nghe gần đây".
private let maxListening = 10

/**
 "Của tôi": một trang cuộn, không chia tab con (người lớn tuổi hay không để ý hàng tab nhỏ trên đầu), mỗi mục một tiêu
 đề to, xếp theo việc hay cần nhất, từ trên xuống:
 1. Đang tụng dở: chạm là tụng tiếp ngay đúng chỗ dở, không hỏi lại.
 2. Đang nghe dở: chạm là nghe tiếp.
 3. Bài tụng đã lưu, 4. Bài nghe đã lưu.
 5. Nghe gần đây, cuối cùng là nút xoá danh sách này (có hỏi lại, vì chạm nhầm là mất cả danh sách).
 Mục nào chưa có bài thì không hiện.
 */
struct LibraryScreen: View {
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var catalogStore: CatalogStore
    @EnvironmentObject private var userData: UserDataStore
    @EnvironmentObject private var player: PlayerController
    @EnvironmentObject private var chantLengths: ChantLengths
    @State private var confirmClear = false

    var body: some View {
        let catalog = catalogStore.catalog
        let minutes = chantLengths.minutes(userData.chantPace)
        let nowPlaying = player.nowPlaying
        // Chỗ tụng dở, chỗ nghe dở đều lưu theo thứ tự mới nhất trước.
        let chantsInProgress = userData.chantProgress.keys
            .compactMap { id in catalog.chantById[id].flatMap { $0.trackIds.isEmpty ? $0 : nil } }
            .toChantItems(userData.chantProgress, minutes: minutes)
        let listening = Array(userData.positions.keys.compactMap { catalog.trackById[$0] }.prefix(maxListening))
            .toTrackItems(catalog, favorites: userData.favorites, positions: userData.positions, nowPlaying: nowPlaying)
        let listeningIds = Set(listening.map(\.track.id))
        let favoriteChants = catalog.standaloneChants.filter { userData.favoriteChants.contains($0.id) }
            .toChantItems(userData.chantProgress, minutes: minutes)
        let favorites = catalog.tracks.filter { userData.favorites.contains($0.id) }
            .toTrackItems(catalog, favorites: userData.favorites, positions: userData.positions, nowPlaying: nowPlaying)
        let recents = recentItems(userData.recents, catalog: catalog, videos: userData.recentVideos,
                                  favorites: userData.favorites, positions: userData.positions, nowPlaying: nowPlaying)
            .filter { item in
                if case .track(let track) = item { return !listeningIds.contains(track.track.id) }
                return true
            }
        let isEmpty = chantsInProgress.isEmpty && listening.isEmpty && favoriteChants.isEmpty && favorites.isEmpty &&
            recents.isEmpty
        Group {
            if catalogStore.isLoaded && isEmpty {
                ScrollView {
                    EmptyState(
                        title: "Chưa có bài nào ở đây",
                        message: "Bài bác đang tụng dở, đang nghe dở và các bài bác đã lưu sẽ hiện ở đây, để mở lại cho" +
                            " nhanh. Muốn lưu một bài kinh, bác chạm vào hình trái tim bên cạnh bài, hoặc nút \"Lưu vào" +
                            " Của tôi\" ở đầu bài tụng."
                    )
                }
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        if !chantsInProgress.isEmpty {
                            SectionHeader(title: "Đang tụng dở", subtitle: "Chạm vào bài để tụng tiếp đúng chỗ đang dở")
                            ForEach(chantsInProgress) { item in
                                ChantCard(item: item) { router.push(.chant(item.chant.id, resume: true)) }
                            }
                        }
                        if !listening.isEmpty {
                            SectionHeader(title: "Đang nghe dở", subtitle: "Chạm vào bài để nghe tiếp")
                            TrackRows(items: listening, announceRemoval: true)
                        }
                        if !favoriteChants.isEmpty {
                            SectionHeader(title: "Bài tụng đã lưu")
                            ForEach(favoriteChants) { item in
                                ChantCard(item: item) { router.push(.chant(item.chant.id, resume: false)) }
                            }
                        }
                        if !favorites.isEmpty {
                            SectionHeader(title: "Bài nghe đã lưu")
                            TrackRows(items: favorites, announceRemoval: true)
                        }
                        if !recents.isEmpty {
                            SectionHeader(title: "Nghe gần đây")
                            RecentRows(items: recents, announceRemoval: true)
                            Button { confirmClear = true } label: {
                                IconLabel(systemImage: "trash", title: "Xoá danh sách nghe gần đây", style: .titleMedium,
                                          iconSize: 20)
                            }
                            .appStyle(.outlined, minHeight: 52, fullWidth: true)
                            .padding(16)
                        }
                    }
                    .padding(.top, 4)
                    .padding(.bottom, 24)
                }
            }
        }
        .screenBackdrop()
        .alert("Xoá danh sách nghe gần đây?", isPresented: $confirmClear) {
            Button("Không xoá", role: .cancel) {}
            Button("Xoá", role: .destructive) { userData.clearRecents() }
        } message: {
            Text("Các bài trong mục Nghe gần đây sẽ không còn hiện ở đây và ở Trang chủ. Bài đang nghe dở và các bài đã" +
                 " lưu vẫn giữ nguyên.")
        }
    }
}

/**
 Các bài kinh trong một danh sách: chạm vào bài thì phát cả danh sách từ bài đó (đang nghe dở thì nghe tiếp) và mở màn
 hình đang phát; chạm hình trái tim để lưu hay bỏ lưu.

 - announceRemoval: bỏ lưu thì báo kèm nút "Lấy lại", vì ở tab Của tôi bài biến mất ngay khỏi "Bài nghe đã lưu"
 */
struct TrackRows: View {
    let items: [TrackItem]
    var announceRemoval = false
    @EnvironmentObject private var container: AppContainer

    var body: some View {
        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
            TrackRow(
                item: item,
                onTap: { container.playAndOpen(items.map(\.track), index: index) },
                onToggleFavorite: { container.toggleFavorite(item.track.id, announceRemoval: announceRemoval) }
            )
        }
    }
}

/**
 "Nghe gần đây": bài kinh thì phát nối tiếp các bài kinh khác trong danh sách; video YouTube thì mở trên YouTube (trình
 phát chính thức, như bản phát hành Android).
 */
struct RecentRows: View {
    let items: [RecentItem]
    var announceRemoval = false
    @EnvironmentObject private var container: AppContainer
    @Environment(\.openURL) private var openURL

    var body: some View {
        let tracks = items.compactMap { item -> Track? in
            if case .track(let entry) = item { return entry.track }
            return nil
        }
        ForEach(items) { item in
            switch item {
            case .track(let entry):
                TrackRow(
                    item: entry,
                    onTap: {
                        container.playAndOpen(tracks, index: tracks.firstIndex(of: entry.track) ?? 0)
                    },
                    onToggleFavorite: { container.toggleFavorite(entry.track.id, announceRemoval: announceRemoval) }
                )
            case .video(let video, let isCurrent, let isPlaying):
                YouTubeVideoRow(video: video, isCurrent: isCurrent, isPlaying: isPlaying, showUploader: true) {
                    if let url = URL(string: youTubeWatchUrl(video.id)) { openURL(url) }
                }
            }
        }
    }
}
