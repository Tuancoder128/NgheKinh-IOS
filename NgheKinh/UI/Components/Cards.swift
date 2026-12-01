import SwiftUI

/// Bấm vào thì mờ đi một chút, như hiệu ứng bấm của thẻ.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.75 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/**
 Thẻ của một bài trong danh sách (bài kinh, video): nền chỉ sáng hơn nền màn hình một chút, viền mảnh, để các bài tách
 nhau rõ mà vẫn nhẹ mắt. [accessory] (như nút yêu thích) nằm bên phải, bấm riêng.
 */
struct ListItemCard<Content: View, Accessory: View>: View {
    let action: () -> Void
    @ViewBuilder let content: () -> Content
    @ViewBuilder let accessory: () -> Accessory
    @Environment(\.appColors) private var colors

    var body: some View {
        HStack(spacing: 0) {
            Button(action: action) {
                HStack(spacing: 0) { content() }
                    .padding(.leading, 12)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle())
            accessory()
                .padding(.trailing, 4)
        }
        .padding(.trailing, 8)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(colors.surfaceContainer.opacity(0.85)))
        .roundedBorder(colors.onSurface.opacity(0.1), radius: 16)
        .padding(.horizontal, 16)
        .padding(.vertical, 5)
    }
}

extension ListItemCard where Accessory == EmptyView {
    init(action: @escaping () -> Void, @ViewBuilder content: @escaping () -> Content) {
        self.action = action
        self.content = content
        accessory = { EmptyView() }
    }
}

/**
 Một bài kinh trong danh sách: ảnh bìa theo màu chủ đề, tên bài, người tụng · thời lượng, bài đang nghe dở thì có đồng
 hồ và chỗ dừng màu vàng; bên phải là nút yêu thích. Chữ to cho người lớn tuổi dễ đọc.
 */
struct TrackRow: View {
    let item: TrackItem
    let onTap: () -> Void
    let onToggleFavorite: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        ListItemCard(action: onTap) {
            ZStack {
                TrackArtwork(category: item.category, size: 56)
                if item.isCurrent {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.black.opacity(0.4))
                        .frame(width: 56, height: 56)
                    PlayingBars(isPlaying: item.isPlaying, color: .white)
                }
            }
            Spacer().frame(width: 14)
            VStack(alignment: .leading, spacing: 0) {
                Text(item.track.title)
                    .appFont(size: 20, weight: .medium, lineHeight: 26)
                    .foregroundColor(item.isCurrent ? colors.primary : colors.onSurface)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                let meta = [item.track.reciter, formatLength(item.track.durationSec)].compactMap { $0 }.joined(separator: " · ")
                if !meta.isEmpty {
                    Text(meta)
                        .appFont(.bodyLarge)
                        .foregroundColor(colors.onSurfaceVariant)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                if let resume = item.resumeMs, resume > 0 {
                    HStack(spacing: 6) {
                        Image(systemName: "clock").font(.system(size: 15, weight: .semibold))
                        Text("Đang nghe dở · \(formatClock(resume))").appFont(.bodyLarge, weight: .semibold)
                    }
                    .foregroundColor(colors.primary)
                    .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } accessory: {
            Button(action: onToggleFavorite) {
                Image(systemName: item.isFavorite ? "heart.fill" : "heart")
                    .font(.system(size: 22))
                    .foregroundColor(item.isFavorite ? colors.primary : colors.onSurface)
                    .frame(width: 48, height: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.isFavorite ? "Bỏ yêu thích" : "Yêu thích")
        }
    }
}

/**
 Thẻ một chủ đề. Icon đúng ý nghĩa chủ đề nằm trong vòng tròn sáng ở góc trên, hình to mờ của chính icon đó ở góc dưới.
 Tên chủ đề chữ to, đậm, có bóng mờ để nổi trên nền màu.
 */
struct CategoryCard: View {
    let category: Category
    let trackCount: Int
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 0) {
                TopicIcon(key: category.icon, tint: .white)
                    .frame(width: 30, height: 30)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(Color.white.opacity(0.18)))
                Spacer(minLength: 12)
                Text(category.title)
                    .appFont(.titleLarge, weight: .bold)
                    .foregroundColor(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .shadow(color: .black.opacity(0.45), radius: 3, x: 0, y: 1)
                Text(category.videos.isEmpty ? "\(trackCount) bài" : "\(trackCount) video")
                    .appFont(.labelLarge)
                    .foregroundColor(.white.opacity(0.9))
            }
            .padding(14)
            .frame(width: 196, alignment: .leading)
            .frame(minHeight: 140, alignment: .topLeading)
            .background(
                ZStack(alignment: .bottomTrailing) {
                    gradientFill(category.colors)
                    TopicIcon(key: category.icon, tint: .white.opacity(0.14))
                        .frame(width: 88, height: 88)
                        .offset(x: 10, y: 10)
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(PressableStyle())
    }
}

/// Tên một mục; [subtitle] là dòng gợi ý nhỏ dưới tên.
struct SectionHeader: View {
    let title: String
    var subtitle: String?
    var action: String?
    var onAction: (() -> Void)?
    @Environment(\.appColors) private var colors

    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).appFont(.titleLarge).foregroundColor(colors.onSurface)
                if let subtitle {
                    Text(subtitle).appFont(.bodyMedium).foregroundColor(colors.onSurfaceVariant).padding(.trailing, 12)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let action, let onAction {
                Button(action: onAction) { Text(action).appFont(.labelLarge) }.appStyle(.text, minHeight: 40)
            }
        }
        .padding(.leading, 20)
        .padding(.trailing, 8)
        .padding(.top, 20)
        .padding(.bottom, 6)
    }
}

struct EmptyState: View {
    let title: String
    let message: String
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(spacing: 4) {
            LeafMark(tint: colors.primary.opacity(0.45)).frame(width: 72, height: 72)
            Spacer().frame(height: 8)
            Text(title).appFont(.titleMedium).foregroundColor(colors.onSurface).multilineTextAlignment(.center)
            Text(message).appFont(.bodyMedium).foregroundColor(colors.onSurfaceVariant).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 32)
        .padding(.vertical, 48)
    }
}

/// Nhãn nhỏ phía trên một hàng thẻ.
struct RowCaption: View {
    let text: String
    @Environment(\.appColors) private var colors

    var body: some View {
        Text(text)
            .appFont(.labelLarge)
            .foregroundColor(colors.onSurfaceVariant)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 8)
    }
}

/// Hàng thẻ các chủ đề, cuộn ngang. Chủ đề gồm bài audio mở danh sách bài; chủ đề gồm video mở trình phát YouTube.
struct CategoryRow: View {
    let categories: [CategoryItem]
    let onOpenCategory: (String) -> Void
    let onOpenVideos: (String) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 12) {
                ForEach(categories) { entry in
                    CategoryCard(category: entry.category, trackCount: entry.trackCount) {
                        if entry.category.videos.isEmpty {
                            onOpenCategory(entry.category.id)
                        } else {
                            onOpenVideos(entry.category.id)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
        }
    }
}

/// Hàng thẻ playlist YouTube, cuộn ngang.
struct PlaylistRow: View {
    let playlists: [YouTubePlaylist]
    let onOpenPlaylist: (String) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 12) {
                ForEach(playlists) { playlist in
                    YouTubePlaylistCard(playlist: playlist) { onOpenPlaylist(playlist.id) }
                }
            }
            .padding(.horizontal, 16)
        }
    }
}

/// Bài giảng của một vị thầy: hàng audio rồi các hàng video. Dùng ở màn hình chuyên đề và trang tiểu sử.
struct TeacherContent: View {
    let item: TeacherItem
    let onOpenCategory: (String) -> Void
    let onOpenPlaylist: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !item.categories.isEmpty {
                RowCaption(text: "Nghe audio")
                CategoryRow(categories: item.categories, onOpenCategory: onOpenCategory, onOpenVideos: onOpenPlaylist)
            }
            ForEach(Array(item.videoRows.enumerated()), id: \.offset) { _, row in
                RowCaption(text: row.channelName.map { "Video kênh \($0)" } ?? "Video tuyển chọn từ nhiều kênh")
                PlaylistRow(playlists: row.playlists, onOpenPlaylist: onOpenPlaylist)
            }
        }
    }
}
