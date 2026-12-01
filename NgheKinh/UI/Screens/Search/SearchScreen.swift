import Combine
import SwiftUI

/// Chỉ mục tìm kiếm của danh mục đang dùng, dựng lại ở luồng nền mỗi khi danh mục đổi.
@MainActor
final class SearchModel: ObservableObject {
    @Published private(set) var index: SearchIndex?
    private var subscription: AnyCancellable?
    private var buildTask: Task<Void, Never>?

    init(catalog: CatalogStore) {
        subscription = catalog.$catalog
            .receive(on: DispatchQueue.main)
            .sink { [weak self] catalog in self?.build(catalog) }
    }

    private func build(_ catalog: Catalog) {
        buildTask?.cancel()
        buildTask = Task { [weak self] in
            let built = await Task.detached(priority: .userInitiated) { SearchIndex(catalog) }.value
            guard !Task.isCancelled else { return }
            self?.index = built
        }
    }
}

/**
 Tìm bài kinh nghe, bài tụng, văn khấn, video và chuyên đề; gõ không dấu cũng được, hay bấm micro rồi nói tên bài. Ô tìm
 kiếm trống thì có nút to "Bấm rồi nói tên bài cần tìm", chữ gợi ý tìm nhanh và mọi bài kinh, chia theo chủ đề. Chữ to,
 nút to cho người lớn tuổi. Chạm "Tìm" trên bàn phím, chạm chữ gợi ý hay kéo danh sách thì bàn phím tự ẩn.
 */
struct SearchScreen: View {
    @EnvironmentObject private var catalogStore: CatalogStore

    var body: some View {
        SearchView(catalog: catalogStore)
    }
}

private struct SearchView: View {
    @StateObject private var model: SearchModel
    @StateObject private var listener = SpeechListener()
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var userData: UserDataStore
    @EnvironmentObject private var player: PlayerController
    @EnvironmentObject private var chantLengths: ChantLengths
    @Environment(\.appColors) private var colors
    @State private var query = ""
    @State private var listening = false
    /// Điện thoại không nghe được giọng nói: ẩn nút micro, báo gõ chữ.
    @State private var noVoice = false
    @FocusState private var focused: Bool

    init(catalog: CatalogStore) {
        _model = StateObject(wrappedValue: SearchModel(catalog: catalog))
    }

    var body: some View {
        VStack(spacing: 0) {
            SearchField(
                query: $query,
                focused: $focused,
                onVoice: noVoice || !listener.isAvailable ? nil : { startListening() }
            )
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        Color.clear.frame(height: 0).id("top")
                        if let index = model.index {
                            results(index)
                        } else {
                            ProgressView()
                                .controlSize(.large)
                                .tint(colors.primary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 48)
                        }
                    }
                    .padding(.bottom, 24)
                }
                .scrollDismissesKeyboard(.immediately)
                // Đổi từ khoá thì xem kết quả từ đầu.
                .onChange(of: query) { _ in proxy.scrollTo("top", anchor: .top) }
            }
        }
        .screenBackdrop()
        .sheet(isPresented: $listening, onDismiss: { listener.cancel() }) {
            ListeningSheet(listener: listener, prompt: "Bác nói tên bài kinh hay tên thầy", onDismiss: {
                listener.cancel()
                listening = false
            })
            .presentationDetents([.medium, .large])
        }
        .onChange(of: listener.errorMessage) { message in
            if message == noVoiceMessage { noVoice = true }
        }
    }

    /// Nói tên bài thay cho gõ chữ, bằng bộ nghe giọng nói của điện thoại. Nghe xong thì tìm luôn.
    private func startListening() {
        focused = false
        listening = true
        listener.start { spoken in
            var text = spoken.trimmingCharacters(in: .whitespacesAndNewlines)
            while let last = text.last, ".,!?;:".contains(last) { text.removeLast() }
            query = text
        }
    }

    private func pick(_ word: String) {
        query = word
        focused = false
    }

    // MARK: - Kết quả

    @ViewBuilder
    private func results(_ index: SearchIndex) -> some View {
        let catalog = index.catalog
        let searchQuery = SearchQuery(query)
        if searchQuery.isEmpty {
            // Ô tìm kiếm trống: nút micro, chữ gợi ý và mọi bài kinh, chia theo chủ đề.
            if noVoice || !listener.isAvailable {
                Text(noVoiceMessage).appFont(.bodyLarge).foregroundColor(colors.error)
                    .padding(.horizontal, 20).padding(.vertical, 8)
            } else {
                Button { startListening() } label: {
                    IconLabel(systemImage: "mic.fill", title: "Bấm rồi nói tên bài cần tìm", style: .titleMedium,
                              iconSize: 24)
                }
                .appStyle(.filled, minHeight: 64, fullWidth: true)
                .padding(.horizontal, 16)
                .padding(.vertical, 4)
            }
            if !index.suggestions.isEmpty {
                SuggestionButtons(words: index.suggestions, onPick: { pick($0) })
            }
            if !catalog.tracks.isEmpty {
                let all = catalog.tracks.toTrackItems(catalog, favorites: userData.favorites,
                                                      positions: userData.positions, nowPlaying: player.nowPlaying)
                SectionHeader(title: "Tất cả bài kinh", subtitle: "\(all.count) bài, xếp theo chủ đề")
                ForEach(index.groups, id: \.start) { group in
                    Text("\(group.title) · \(group.count) bài")
                        .appFont(.titleMedium, weight: .bold)
                        .foregroundColor(colors.primary)
                        .padding(.horizontal, 20)
                        .padding(.top, 16)
                        .padding(.bottom, 4)
                    ForEach(group.start..<(group.start + group.count), id: \.self) { position in
                        trackRow(all, position)
                    }
                }
            }
        } else {
            let mode = index.matchMode(searchQuery)
            let tracks = search(index.tracks, searchQuery, mode)
                .toTrackItems(catalog, favorites: userData.favorites, positions: userData.positions,
                              nowPlaying: player.nowPlaying)
            let chants = search(index.chants, searchQuery, mode)
                .toChantItems(userData.chantProgress, minutes: chantLengths.minutes(userData.chantPace))
            let prayers = search(index.prayers, searchQuery, mode)
            let videos = search(index.videos, searchQuery, mode)
            let spotlights = search(index.spotlights, searchQuery, mode)
            if tracks.isEmpty && chants.isEmpty && prayers.isEmpty && videos.isEmpty && spotlights.isEmpty {
                EmptyState(
                    title: "Không tìm thấy bài phù hợp",
                    message: "Thử gõ ngắn hơn, chỉ tên bài hay tên thầy; gõ không dấu cũng được, như: dia tang, a di da."
                )
                if !index.suggestions.isEmpty {
                    SectionHeader(title: "Thử tìm")
                    SuggestionButtons(words: index.suggestions, onPick: { pick($0) })
                }
            } else {
                if !chants.isEmpty {
                    SectionHeader(title: "Bài tụng (\(chants.count))")
                    ForEach(chants) { item in
                        ChantCard(item: item) { open(.chant(item.chant.id, resume: false)) }
                    }
                }
                if !prayers.isEmpty {
                    SectionHeader(title: "Văn khấn (\(prayers.count))")
                    ForEach(prayers) { prayer in
                        PrayerCard(prayer: prayer) { open(.prayer(prayer.id)) }
                    }
                }
                if !videos.isEmpty {
                    SectionHeader(title: "Video (\(videos.count))")
                    ForEach(videos) { link in
                        SearchLinkRow(link: link) { open(route(link)) }
                    }
                }
                if !spotlights.isEmpty {
                    SectionHeader(title: "Chuyên đề (\(spotlights.count))")
                    ForEach(spotlights) { link in
                        SearchLinkRow(link: link) { open(route(link)) }
                    }
                }
                if !tracks.isEmpty {
                    SectionHeader(title: "Bài kinh nghe (\(tracks.count))")
                    ForEach(tracks.indices, id: \.self) { position in
                        trackRow(tracks, position)
                    }
                }
            }
        }
    }

    private func trackRow(_ items: [TrackItem], _ position: Int) -> some View {
        let item = items[position]
        return TrackRow(
            item: item,
            onTap: {
                // Mở trình phát thì cất bàn phím, để bàn phím không nằm đè lên trình phát.
                focused = false
                container.playAndOpen(items.map(\.track), index: position)
            },
            onToggleFavorite: { container.toggleFavorite(item.track.id) }
        )
    }

    private func open(_ route: Route) {
        focused = false
        router.push(route)
    }

    /// Chủ đề video, phim, playlist mở trình phát chính thức của YouTube; chuyên đề, tiểu sử mở trang của chúng.
    private func route(_ link: SearchLink) -> Route {
        switch link.kind {
        case .topicVideos, .highlight, .playlist: return .youTubePlaylist(link.linkId)
        case .spotlight: return .spotlight(link.linkId)
        case .biography: return .biography(link.linkId)
        }
    }
}

/**
 Ô tìm kiếm chữ to, cao, bo tròn. Bấm "Tìm" trên bàn phím thì ẩn bàn phím. Bên phải là nút xoá chữ đã gõ và nút micro
 vàng để nói tên bài.

 - onVoice: mở bộ nghe giọng nói; nil khi điện thoại không nghe được giọng nói
 */
private struct SearchField: View {
    @Binding var query: String
    var focused: FocusState<Bool>.Binding
    let onVoice: (() -> Void)?
    @Environment(\.appColors) private var colors

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 22, weight: .medium))
                .foregroundColor(colors.onSurfaceVariant)
                .padding(.leading, 16)
            TextField("", text: $query, prompt: Text("Tìm bài kinh, video…").foregroundColor(colors.onSurfaceVariant))
                .appFont(size: 20, weight: .medium, lineHeight: 26)
                .foregroundColor(colors.onSurface)
                .focused(focused)
                .submitLabel(.search)
                .onSubmit { focused.wrappedValue = false }
                .autocorrectionDisabled()
                .padding(.vertical, 12)
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 22))
                        .foregroundColor(colors.onSurfaceVariant)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Xoá chữ đã gõ")
            }
            if let onVoice {
                Button(action: onVoice) {
                    Image(systemName: "mic.fill")
                        .font(.system(size: 22))
                        .foregroundColor(colors.primary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Tìm bằng giọng nói")
            }
        }
        .padding(.trailing, 6)
        .frame(minHeight: 60)
        .background(Capsule().fill(colors.surfaceContainerHigh))
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

/// Chữ gợi ý tìm nhanh: nút to, chữ to, hết chỗ thì xuống dòng nên thấy hết, không phải vuốt ngang.
private struct SuggestionButtons: View {
    let words: [String]
    let onPick: (String) -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        FlowLayout(spacing: 10, lineSpacing: 10) {
            ForEach(words, id: \.self) { word in
                Button { onPick(word) } label: {
                    Text(word)
                        .appFont(.titleMedium)
                        .foregroundColor(colors.onSurface)
                        .padding(.horizontal, 18)
                        .frame(minHeight: 48)
                        .background(Capsule().fill(colors.surfaceContainerHigh))
                        .overlay(Capsule().strokeBorder(colors.outlineVariant, lineWidth: 1))
                        .contentShape(Capsule())
                }
                .buttonStyle(PressableStyle())
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
    }
}

/**
 Một video, playlist hay chuyên đề trong kết quả, trên thẻ như dòng bài kinh: ảnh bên trái (ảnh video 16:9, hay ảnh
 chân dung tròn), tên chữ to, dòng phụ, mũi tên.
 */
private struct SearchLinkRow: View {
    let link: SearchLink
    let onTap: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        ListItemCard(action: onTap) {
            picture
            Spacer().frame(width: 14)
            VStack(alignment: .leading, spacing: 0) {
                Text(link.title)
                    .appFont(size: 18, weight: .medium, lineHeight: 24)
                    .foregroundColor(colors.onSurface)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                if let subtitle = link.subtitle {
                    Text(subtitle).appFont(.bodyLarge).foregroundColor(colors.onSurfaceVariant).lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right").foregroundColor(colors.onSurfaceVariant).padding(.horizontal, 4)
        }
    }

    @ViewBuilder
    private var picture: some View {
        switch link.kind {
        case .spotlight, .biography:
            // Ảnh chân dung tròn; chưa có ảnh hay chưa tải được thì là lá Bồ-đề trên nền vàng nhạt.
            ZStack {
                Circle().fill(colors.primaryContainer)
                LeafMark(tint: colors.onPrimaryContainer).frame(width: 30, height: 30)
                if let url = link.imageUrl {
                    RemoteImage(url: url, alignment: .top).clipShape(Circle())
                }
            }
            .frame(width: 56, height: 56)
        default:
            // Ảnh 16:9 của video, nút phát ở giữa; chưa tải được ảnh thì chỉ có nút phát.
            ZStack {
                colors.surfaceContainerHighest
                RemoteImage(url: link.imageUrl)
                Image(systemName: "play.circle.fill").font(.system(size: 30)).foregroundColor(.white.opacity(0.92))
            }
            .frame(width: 112, height: 63)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }
}
