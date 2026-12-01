import SwiftUI

/**
 Xem video YouTube bằng trình phát chính thức của YouTube (như bản phát hành Android): cả playlist của một kênh, hay
 playlist tự chọn (của một vị thầy, chủ đề gồm video, video nổi bật) với danh sách video bên dưới để chọn. Theo quy định
 của YouTube, video chỉ phát khi đang hiện trên màn hình. Video bắt đầu phát thì được ghi vào "Nghe gần đây".
 */
struct YouTubePlaylistScreen: View {
    let playlistId: String
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var catalogStore: CatalogStore
    @EnvironmentObject private var userData: UserDataStore
    @EnvironmentObject private var player: PlayerController
    @Environment(\.appColors) private var colors
    @Environment(\.openURL) private var openURL
    /// Video đang chọn trong playlist tự chọn.
    @State private var currentIndex = 0
    @State private var isPlaying = false

    var body: some View {
        let found = catalogStore.catalog.youtubePlaylist(playlistId)
        VStack(spacing: 0) {
            BackHeader(title: found?.playlist.title ?? "", onBack: { router.back() })
            if let found {
                if found.playlist.isCurated {
                    curated(found.playlist, owner: found.owner)
                } else {
                    embeddedPlaylist(found.playlist, owner: found.owner)
                }
            } else if !catalogStore.isLoaded {
                ProgressView().controlSize(.large).tint(colors.primary).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    EmptyState(title: "Không tìm thấy playlist này",
                               message: "Có thể playlist đã được đổi trong danh mục mới.")
                }
            }
        }
        .screenBackdrop()
        // Không phát chồng tiếng: tạm dừng bài kinh đang nghe khi mở trình phát YouTube.
        .onAppear { player.pause() }
    }

    /// Trình phát chính thức của YouTube cho cả playlist.
    private func embeddedPlaylist(_ playlist: YouTubePlaylist, owner: String) -> some View {
        VStack(spacing: 0) {
            YouTubePlayerView(content: .playlist(playlist.id), onVideoId: { videoStarted($0, playlist: playlist, owner: owner) })
                .aspectRatio(16.0 / 9.0, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .background(Color.black)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    PlaylistTitle(playlist: playlist, owner: owner)
                    NoteCard(text: "Video phát bằng trình phát chính thức của YouTube. Theo quy định của YouTube, video" +
                             " chỉ phát khi đang hiện trên màn hình.")
                        .padding(.top, 16)
                    Button {
                        if let url = URL(string: youTubePlaylistUrl(playlist.id)) { openURL(url) }
                    } label: {
                        IconLabel(systemImage: "link", title: "Mở trên YouTube")
                    }
                    .appStyle(.outlined)
                    .padding(.top, 12)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
            }
        }
    }

    /// Playlist tự chọn: mở ra là video đầu tự phát; bấm video khác trong danh sách để đổi, hết video thì sang video kế.
    private func curated(_ playlist: YouTubePlaylist, owner: String) -> some View {
        let videos = playlist.videos.map { $0.toYouTubeVideo() }
        let index = currentIndex.clamped(0, max(videos.count - 1, 0))
        return VStack(spacing: 0) {
            YouTubePlayerView(
                content: videos.at(index).map { YouTubePlayerView.Content.video($0.id) },
                onPlayingChange: { playing in
                    isPlaying = playing
                    // Video bắt đầu phát thì ghi vào "Nghe gần đây".
                    if playing, let video = videos.at(currentIndex) {
                        videoStarted(video.id, playlist: playlist, owner: owner)
                    }
                },
                onEnded: {
                    if currentIndex < videos.count - 1 { currentIndex += 1 }
                }
            )
            .aspectRatio(16.0 / 9.0, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .background(Color.black)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        PlaylistTitle(playlist: playlist, owner: owner)
                        NoteCard(text: "Video phát bằng trình phát chính thức của YouTube. Theo quy định của YouTube," +
                                 " video chỉ phát khi đang hiện trên màn hình.")
                            .padding(.top, 12)
                    }
                    .padding(16)
                    ForEach(Array(videos.enumerated()), id: \.element.id) { position, video in
                        YouTubeVideoRow(video: video, isCurrent: position == index, isPlaying: isPlaying,
                                        showUploader: true) {
                            currentIndex = position
                        }
                    }
                }
                .padding(.bottom, 16)
            }
        }
    }

    /**
     Trình phát của YouTube bắt đầu phát video [videoId]: ghi vào "Nghe gần đây". Khi phát cả playlist, trình phát chỉ
     báo mã video nên phải hỏi YouTube tên video.
     */
    private func videoStarted(_ videoId: String, playlist: YouTubePlaylist, owner: String) {
        if let known = playlist.videos.first(where: { $0.id == videoId }) {
            userData.addRecentVideo(RecentVideo(id: known.id, title: known.title, channel: known.channel ?? owner,
                                                durationSec: known.durationSec.map(Int64.init)))
            return
        }
        Task {
            // Không có mạng thì thôi, không ghi video thiếu tên.
            guard let info = try? await fetchYouTubeOEmbed(videoId) else { return }
            userData.addRecentVideo(RecentVideo(id: videoId, title: info.title, channel: info.authorName ?? owner))
        }
    }
}

/// Tên playlist, kênh (hay vị thầy) và số video.
private struct PlaylistTitle: View {
    let playlist: YouTubePlaylist
    let owner: String
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(playlist.title).appFont(.headlineSmall).foregroundColor(colors.onSurface)
            let meta = [owner, playlist.displayCount.map { "\($0) video" }].compactMap { $0 }.joined(separator: " · ")
            if !meta.isEmpty {
                Text(meta).appFont(.bodyMedium).foregroundColor(colors.onSurfaceVariant)
            }
        }
    }
}

/// Lời ghi chú nhỏ trên nền nhạt, có biểu tượng thông tin.
struct NoteCard: View {
    let text: String
    @Environment(\.appColors) private var colors

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle.fill").font(.system(size: 17))
            Text(text).appFont(.bodySmall).frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundColor(colors.onSecondaryContainer)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(colors.secondaryContainer))
    }
}
