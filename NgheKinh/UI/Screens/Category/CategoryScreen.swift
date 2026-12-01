import SwiftUI

/// Các bài kinh của một chủ đề: bìa chủ đề có nút "Phát tất cả", rồi từng bài.
struct CategoryScreen: View {
    let categoryId: String
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var catalogStore: CatalogStore
    @EnvironmentObject private var userData: UserDataStore
    @EnvironmentObject private var player: PlayerController
    @Environment(\.appColors) private var colors

    var body: some View {
        let catalog = catalogStore.catalog
        let category = catalog.categoryById[categoryId]
        let tracks = catalog.tracksIn(categoryId)
        let items = tracks.toTrackItems(catalog, favorites: userData.favorites, positions: userData.positions,
                                        nowPlaying: player.nowPlaying)
        VStack(spacing: 0) {
            BackHeader(title: category?.title ?? "", onBack: { router.back() })
            if let category {
                if items.isEmpty {
                    ScrollView {
                        EmptyState(title: "Chủ đề này chưa có bài", message: "Danh mục sẽ được bổ sung trong lần cập nhật tới.")
                    }
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            CategoryHeader(
                                category: category,
                                trackCount: items.count,
                                totalDurationSec: tracks.reduce(0) { $0 + ($1.durationSec ?? 0) },
                                onPlayAll: { container.playAndOpen(tracks, index: 0) }
                            )
                            TrackRows(items: items)
                        }
                        .padding(.bottom, 24)
                    }
                }
            } else if !catalogStore.isLoaded {
                // Danh mục đang được tải.
                ProgressView().controlSize(.large).tint(colors.primary).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    EmptyState(title: "Không tìm thấy chủ đề này", message: "Có thể chủ đề đã được đổi tên trong danh mục mới.")
                }
            }
            Spacer(minLength: 0)
        }
        .screenBackdrop()
    }
}

/// Bìa chủ đề: nền màu chủ đề, icon trong vòng sáng, tên, số bài và tổng thời lượng, nút trắng "Phát tất cả".
private struct CategoryHeader: View {
    let category: Category
    let trackCount: Int
    let totalDurationSec: Int
    let onPlayAll: () -> Void

    var body: some View {
        let accent = gradientColors(category.colors).end
        VStack(alignment: .leading, spacing: 0) {
            TopicIcon(key: category.icon, tint: .white)
                .frame(width: 40, height: 40)
                .frame(width: 60, height: 60)
                .background(Circle().fill(Color.white.opacity(0.18)))
            Text(category.title).appFont(.headlineSmall).foregroundColor(.white).padding(.top, 12)
            if let subtitle = category.subtitle {
                Text(subtitle).appFont(.bodyMedium).foregroundColor(.white.opacity(0.85))
            }
            Text(["\(trackCount) bài", formatLength(totalDurationSec)].compactMap { $0 }.joined(separator: " · "))
                .appFont(.labelLarge)
                .foregroundColor(.white.opacity(0.8))
                .padding(.top, 4)
            Button(action: onPlayAll) {
                IconLabel(systemImage: "play.fill", title: "Phát tất cả")
            }
            .appStyle(.white(accent))
            .padding(.top, 16)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            ZStack(alignment: .trailing) {
                gradientFill(category.colors)
                TopicIcon(key: category.icon, tint: .white.opacity(0.13))
                    .frame(width: 150, height: 150)
                    .offset(x: 40)
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
}
