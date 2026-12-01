import SwiftUI

/// Tên kênh YouTube và cách phát: trình phát chính thức của YouTube, chỉ phát khi đang hiện trên màn hình.
struct YouTubeChannelHeader: View {
    let name: String
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name).appFont(.titleLarge).foregroundColor(colors.onSurface)
            Text("Video YouTube · chỉ phát khi đang hiện trên màn hình")
                .appFont(.bodySmall)
                .foregroundColor(colors.onSurfaceVariant)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 8)
    }
}

/// Thẻ playlist: ảnh 16:9, nút phát ở giữa, nhãn số video ở góc như cách YouTube hiển thị.
struct YouTubePlaylistCard: View {
    let playlist: YouTubePlaylist
    let onTap: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 0) {
                ZStack(alignment: .bottomTrailing) {
                    colors.surfaceContainerHighest
                    RemoteImage(url: playlist.thumbnailUrl ?? playlist.videos.first.map { youTubeThumbnailUrl($0.id) })
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 40))
                        .foregroundColor(.white.opacity(0.92))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    HStack(spacing: 4) {
                        Image(systemName: "rectangle.stack.fill").font(.system(size: 11))
                        Text(playlist.displayCount.map { "\($0) video" } ?? "Tất cả").appFont(.labelSmall)
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Color.black.opacity(0.8)))
                    .padding(8)
                }
                .frame(width: 224, height: 126)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                Text(playlist.title)
                    .appFont(.titleSmall)
                    .foregroundColor(colors.onSurface)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(width: 220, alignment: .leading)
                    .padding(.horizontal, 2)
                    .padding(.top, 8)
                    .padding(.bottom, 4)
            }
        }
        .buttonStyle(PressableStyle())
    }
}

/**
 Một video trong playlist, trên thẻ như dòng bài kinh: ảnh 16:9 có thời lượng ở góc; video đang phát có vạch nhấp nhô.
 [showUploader]: ghi kênh đăng dưới tiêu đề, cho playlist tự chọn gồm video của nhiều kênh.
 */
struct YouTubeVideoRow: View {
    let video: YouTubeVideo
    let isCurrent: Bool
    let isPlaying: Bool
    var showUploader = false
    let onTap: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        ListItemCard(action: onTap) {
            ZStack(alignment: .bottomTrailing) {
                colors.surfaceContainerHighest
                RemoteImage(url: video.thumbnailUrl)
                if isCurrent {
                    Color.black.opacity(0.4)
                    PlayingBars(isPlaying: isPlaying, color: .white)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                if let seconds = video.durationSec {
                    Text(formatClock(seconds * 1000))
                        .appFont(.labelMedium)
                        .foregroundColor(.white)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(RoundedRectangle(cornerRadius: 4).fill(Color.black.opacity(0.8)))
                        .padding(4)
                }
            }
            .frame(width: 128, height: 72)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            Spacer().frame(width: 12)
            VStack(alignment: .leading, spacing: 2) {
                Text(video.title)
                    .appFont(size: 18, weight: .medium, lineHeight: 24)
                    .foregroundColor(isCurrent ? colors.primary : colors.onSurface)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                if showUploader, let uploader = video.uploader {
                    Text(uploader).appFont(.bodyLarge).foregroundColor(colors.onSurfaceVariant).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
