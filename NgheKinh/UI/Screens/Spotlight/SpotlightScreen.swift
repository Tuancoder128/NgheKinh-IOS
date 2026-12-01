import SwiftUI

/// Một trang trượt của chuyên đề: một vị, kèm bài giảng của vị đó trong app (nếu có).
struct SpotlightPage: Identifiable, Equatable {
    /// Thứ tự trong chuyên đề: 1, 2, 3…
    let order: Int
    /// Tên trang ngắn trên hàng chọn trang, ví dụ "Đệ nhất" (bỏ nhãn ngôi vị ở cuối "Đệ nhất Pháp chủ").
    let title: String
    let person: Biography
    let teacher: TeacherItem?

    var id: String { person.id }
}

/// Khung ảnh chân dung (rộng : cao), gần với tỉ lệ các ảnh gốc.
private let portraitAspectRatio: CGFloat = 0.82
/// Ảnh chưa dừng ở giữa thì phóng nhẹ; dừng lại thì thu về đúng cỡ, như ảnh vừa hiện ra.
private let restingZoom: CGFloat = 1.08
/// Mỗi vị hiện chừng này giây rồi ảnh tự sang vị kế tiếp.
private let autoAdvanceSeconds: UInt64 = 5
/// Trên máy tính bảng hay màn hình ngang, không để ảnh to quá khổ.
private let stageMaxWidth: CGFloat = 520
/// Hé ảnh vị trước và vị sau ở hai bên, để người xem biết còn trang để vuốt.
private let peek: CGFloat = 40
private let pageSpacing: CGFloat = 8
private let stepBadgeSize: CGFloat = 34

/// Đang dừng ở trang nào, và có đang rảnh (không vuốt, đang xem ở đầu màn hình) để ảnh tự sang trang không.
private struct AdvanceKey: Hashable {
    let page: Int
    let idle: Bool
}

/// Vị trí đầu phần ảnh trong khung cuộn: còn ở đầu màn hình thì ảnh mới tự sang trang.
private struct StageTopKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

/**
 Chuyên đề dạng trượt trang: mỗi trang một vị với ảnh chân dung, trên đầu là tên các trang để chuyển nhanh. Dưới ảnh
 là tóm tắt, nút đọc tiểu sử và bài giảng của vị đang xem; cuối màn hình là lời giới thiệu chuyên đề. Cứ 5 giây ảnh tự
 sang vị kế tiếp, hết vị cuối thì quay về vị đầu; đứng yên khi người xem đang vuốt hay đã cuộn xuống đọc phần bên dưới.
 */
struct SpotlightScreen: View {
    let spotlightId: String
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var catalogStore: CatalogStore
    @Environment(\.appColors) private var colors
    @State private var selected = 0
    @State private var dragging = false
    @State private var atTop = true

    var body: some View {
        let catalog = catalogStore.catalog
        let spotlight = catalog.spotlightById[spotlightId]
        let pages = spotlight.map { pagesOf($0, catalog) } ?? []
        VStack(spacing: 0) {
            BackHeader(title: spotlight?.title ?? "", onBack: { router.back() })
            if let spotlight, !pages.isEmpty {
                let current = pages[selected.clamped(0, pages.count - 1)]
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        PortraitStage(
                            spotlight: spotlight,
                            pages: pages,
                            selected: $selected,
                            dragging: $dragging,
                            onOpenBiography: { router.push(.biography($0)) }
                        )
                        .background(
                            GeometryReader { geometry in
                                Color.clear.preference(key: StageTopKey.self,
                                                       value: geometry.frame(in: .named("spotlight")).minY)
                            }
                        )
                        PageDetails(
                            page: current,
                            onOpenBiography: { router.push(.biography($0)) },
                            onOpenCategory: { router.push(.category($0)) },
                            onOpenPlaylist: { router.push(.youTubePlaylist($0)) }
                        )
                        .id(current.id)
                        .transition(.opacity)
                        if let intro = spotlight.intro {
                            IntroCard(intro: intro)
                        }
                    }
                    .animation(.easeInOut(duration: 0.3), value: current.id)
                    .padding(.bottom, 32)
                }
                .coordinateSpace(name: "spotlight")
                .onPreferenceChange(StageTopKey.self) { top in atTop = top >= -1 }
                .task(id: AdvanceKey(page: selected, idle: atTop && !dragging && pages.count > 1)) {
                    guard atTop && !dragging && pages.count > 1 else { return }
                    try? await Task.sleep(nanoseconds: autoAdvanceSeconds * 1_000_000_000)
                    guard !Task.isCancelled else { return }
                    withAnimation(.easeInOut(duration: 0.8)) { selected = (selected + 1) % pages.count }
                }
            } else if !catalogStore.isLoaded {
                ProgressView().controlSize(.large).tint(colors.primary).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    EmptyState(title: "Không tìm thấy chuyên đề này", message: "Có thể đã được đổi trong danh mục mới.")
                }
            }
        }
        .screenBackdrop()
    }

    private func pagesOf(_ spotlight: Spotlight, _ catalog: Catalog) -> [SpotlightPage] {
        let teachers = Dictionary(catalog.teachers.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return spotlight.people.enumerated().map { index, person in
            var title = person.rank
            if title.hasSuffix(spotlight.tenureLabel) {
                title = String(title.dropLast(spotlight.tenureLabel.count)).trimmingCharacters(in: .whitespaces)
            }
            return SpotlightPage(
                order: index + 1,
                title: title.isEmpty ? person.rank : title,
                person: person,
                teacher: person.teacherId.flatMap { teachers[$0] }.map { catalog.teacherItem($0) }
            )
        }
    }
}

/// Phần trượt trang trên nền màu của chuyên đề: dòng giới thiệu ngắn, tên các trang, rồi ảnh từng vị.
private struct PortraitStage: View {
    let spotlight: Spotlight
    let pages: [SpotlightPage]
    @Binding var selected: Int
    @Binding var dragging: Bool
    let onOpenBiography: (String) -> Void
    @State private var dragOffset: CGFloat = 0
    @State private var stageWidth: CGFloat = 320

    var body: some View {
        let accent = gradientColors(spotlight.colors).end
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text("CHUYÊN ĐỀ · \(pages.count) VỊ").appFont(.labelMedium).tracking(2).foregroundColor(.white.opacity(0.8))
                if let subtitle = spotlight.subtitle {
                    Text(subtitle).appFont(.bodyMedium).foregroundColor(.white.opacity(0.9))
                }
            }
            .padding(.horizontal, 20)
            PageTimeline(pages: pages, selected: selected, accent: accent) { index in
                withAnimation(.easeInOut(duration: 0.35)) { selected = index }
            }
            .padding(.top, 12)
            pager.padding(.top, 12)
        }
        .padding(.vertical, 16)
        .frame(maxWidth: stageMaxWidth)
        .background(
            ZStack {
                gradientFill(spotlight.colors)
                LeafWatermark()
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity)
    }

    /// Ảnh các vị nằm cạnh nhau; vuốt ngang để sang vị khác, ảnh hé ở hai bên bấm vào cũng sang vị đó.
    private var pager: some View {
        GeometryReader { geometry in
            let pageWidth = max(geometry.size.width - peek * 2, 1)
            let step = pageWidth + pageSpacing
            let position = CGFloat(selected) - dragOffset / step
            HStack(spacing: pageSpacing) {
                ForEach(Array(pages.enumerated()), id: \.element.id) { index, page in
                    let distance = min(abs(CGFloat(index) - position), 1)
                    PortraitPage(
                        page: page,
                        tenureLabel: spotlight.tenureLabel,
                        settled: index == selected && !dragging,
                        onTap: {
                            // Bấm ảnh đang xem thì mở tiểu sử; bấm ảnh hé ở hai bên thì trượt sang vị đó.
                            if index == selected {
                                onOpenBiography(page.person.id)
                            } else {
                                withAnimation(.easeInOut(duration: 0.35)) { selected = index }
                            }
                        }
                    )
                    .frame(width: pageWidth)
                    .scaleEffect(1 - 0.12 * distance)
                    .opacity(1 - 0.45 * distance)
                }
            }
            .offset(x: peek - CGFloat(selected) * step + dragOffset)
            .gesture(
                DragGesture(minimumDistance: 12)
                    .onChanged { drag in
                        guard abs(drag.translation.width) > abs(drag.translation.height) || dragging else { return }
                        dragging = true
                        dragOffset = drag.translation.width
                    }
                    .onEnded { drag in
                        let threshold = pageWidth / 4
                        var target = selected
                        if drag.predictedEndTranslation.width < -threshold { target += 1 }
                        if drag.predictedEndTranslation.width > threshold { target -= 1 }
                        withAnimation(.easeOut(duration: 0.3)) {
                            selected = target.clamped(0, pages.count - 1)
                            dragOffset = 0
                        }
                        dragging = false
                    }
            )
        }
        // Chiều cao trang: ảnh theo tỉ lệ chân dung, thêm dòng ghi nguồn ảnh.
        .frame(height: max(stageWidth - peek * 2, 0) / portraitAspectRatio + 36)
        .background(
            GeometryReader { geometry in
                Color.clear.preference(key: StageWidthKey.self, value: geometry.size.width)
            }
        )
        .onPreferenceChange(StageWidthKey.self) { stageWidth = $0 }
    }
}

/// Bề ngang phần ảnh trượt, để tính chiều cao ảnh chân dung.
private struct StageWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/**
 Tên các trang trên một đường thời gian: mỗi vị một nút số thứ tự và tên ngắn (Đệ nhất, Đệ nhị…), nối nhau bằng một vạch
 sáng dần tới vị đang xem. Bấm vào một vị để sang trang của vị đó.
 */
private struct PageTimeline: View {
    let pages: [SpotlightPage]
    let selected: Int
    let accent: Color
    let onSelect: (Int) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(pages.enumerated()), id: \.element.id) { index, page in
                let isSelected = index == selected
                Button { onSelect(index) } label: {
                    VStack(spacing: 6) {
                        OrdinalBadge(number: page.order, size: stepBadgeSize, container: isSelected ? .white : accent,
                                     content: isSelected ? accent : .white)
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.7), lineWidth: 1.5))
                        Text(page.title)
                            .appFont(.labelLarge, weight: isSelected ? .bold : .medium)
                            .foregroundColor(isSelected ? .white : .white.opacity(0.75))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .padding(.top, 6)
                    .padding(.bottom, 6)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .background(
            GeometryReader { geometry in
                if pages.count > 1 {
                    // Vạch chạy qua tâm các nút; mỗi vị chiếm một phần bằng nhau của hàng.
                    let step = geometry.size.width / CGFloat(pages.count)
                    let y = 6 + stepBadgeSize / 2
                    Path { path in
                        path.move(to: CGPoint(x: step / 2, y: y))
                        path.addLine(to: CGPoint(x: geometry.size.width - step / 2, y: y))
                    }
                    .stroke(Color.white.opacity(0.3), lineWidth: 2)
                    Path { path in
                        path.move(to: CGPoint(x: step / 2, y: y))
                        path.addLine(to: CGPoint(x: step / 2 + step * CGFloat(selected), y: y))
                    }
                    .stroke(Color.white, lineWidth: 2)
                    .animation(.easeInOut(duration: 0.35), value: selected)
                }
            }
        )
        .padding(.horizontal, 8)
    }
}

/// Một trang trượt: ảnh chân dung kèm tên, rồi dòng ghi nguồn ảnh.
private struct PortraitPage: View {
    let page: SpotlightPage
    let tenureLabel: String
    let settled: Bool
    let onTap: () -> Void
    @State private var zoom: CGFloat = restingZoom

    var body: some View {
        VStack(spacing: 0) {
            Button(action: onTap) { card }
                .buttonStyle(PressableStyle())
                .accessibilityHint(settled ? "Đọc tiểu sử" : "Xem vị này")
            // Giữ chỗ cố định cho dòng ghi nguồn, để các trang luôn cao bằng nhau.
            ZStack {
                if let photo = page.person.photo {
                    PhotoCredit(photo: photo)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 36)
        }
        .onAppear { zoom = settled ? 1 : restingZoom }
        .onChange(of: settled) { isSettled in
            withAnimation(.easeOut(duration: 0.9)) { zoom = isSettled ? 1 : restingZoom }
        }
    }

    private var card: some View {
        let person = page.person
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
        return ZStack(alignment: .bottomLeading) {
            Color.black.opacity(0.25)
            // Lá Bồ-đề chờ ảnh tải xong, hoặc khi không có mạng.
            LeafOutline(tint: .white.opacity(0.3)).frame(width: 96, height: 96)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if let photo = person.photo {
                // Ảnh chân dung: giữ phần đầu, cắt bớt phía dưới.
                RemoteImage(url: photo.url, alignment: .top)
                    .scaleEffect(zoom, anchor: UnitPoint(x: 0.5, y: 0.3))
                    .accessibilityLabel("Ảnh \(person.name)")
            }
            // Nền tối dần ở chân ảnh để chữ trắng luôn rõ, dù ảnh sáng hay tối.
            VStack(spacing: 0) {
                Spacer()
                LinearGradient(colors: [.clear, .black.opacity(0.82)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 200)
            }
            if page.teacher != nil {
                ListenBadge().padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            }
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    OrdinalBadge(number: page.order, size: 28, container: .white.opacity(0.22), content: .white)
                    Text(person.rank).appFont(.labelLarge).foregroundColor(.white.opacity(0.92))
                }
                Text(person.name).appFont(.titleLarge).foregroundColor(.white).lineLimit(2).padding(.top, 8)
                Text(person.lifespan).appFont(.bodyMedium).foregroundColor(.white.opacity(0.85)).padding(.top, 4)
                Text("\(tenureLabel): \(person.tenure)").appFont(.bodyMedium).foregroundColor(.white.opacity(0.85))
            }
            .multilineTextAlignment(.leading)
            .padding(16)
        }
        .aspectRatio(portraitAspectRatio, contentMode: .fit)
        .clipShape(shape)
        .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
    }
}

/// Nhãn ở góc ảnh: vị này có bài giảng nghe được ngay trong app.
private struct ListenBadge: View {
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "headphones").font(.system(size: 12))
            Text("Có bài giảng").appFont(.labelMedium)
        }
        .foregroundColor(.white)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Capsule().fill(Color.black.opacity(0.45)))
    }
}

/// Ghi nguồn ảnh theo giấy phép (tác giả, giấy phép); bấm để mở trang gốc của ảnh trên Wikimedia Commons.
private struct PhotoCredit: View {
    let photo: Photo
    @Environment(\.openURL) private var openURL

    var body: some View {
        Button {
            if let url = URL(string: photo.sourceUrl) { openURL(url) }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "camera.fill").font(.system(size: 12))
                Text("Ảnh: \(photo.author) · \(photo.license)").appFont(.labelSmall).lineLimit(1)
            }
            .foregroundColor(.white.opacity(0.8))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Mở trang gốc của ảnh")
    }
}

/// Phần dưới ảnh của trang đang xem: tóm tắt, nút đọc tiểu sử, rồi bài giảng của Ngài trong app (nếu có).
private struct PageDetails: View {
    let page: SpotlightPage
    let onOpenBiography: (String) -> Void
    let onOpenCategory: (String) -> Void
    let onOpenPlaylist: (String) -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(page.person.summary)
                .appFont(size: 18, lineHeight: 28)
                .foregroundColor(colors.onSurface)
                .padding(.horizontal, 20)
            Button { onOpenBiography(page.person.id) } label: {
                IconLabel(systemImage: "book.fill", title: "Đọc tiểu sử đầy đủ")
            }
            .appStyle(.filled)
            .padding(.horizontal, 20)
            .padding(.top, 16)
            if let teacher = page.teacher {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Nghe pháp của Ngài").appFont(.titleLarge).foregroundColor(colors.onSurface)
                    Text(teacher.teacher.name).appFont(.bodyMedium).foregroundColor(colors.onSurfaceVariant)
                }
                .padding(.horizontal, 20)
                .padding(.top, 28)
                TeacherContent(item: teacher, onOpenCategory: onOpenCategory, onOpenPlaylist: onOpenPlaylist)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 16)
    }
}

/// Lời giới thiệu chuyên đề, ở cuối màn hình.
private struct IntroCard: View {
    let intro: String
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Giới thiệu").appFont(.titleMedium).foregroundColor(colors.onSurface)
            Text(intro).appFont(size: 16, lineHeight: 26).foregroundColor(colors.onSurface)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(colors.surfaceContainerLow))
        .padding(.horizontal, 16)
        .padding(.top, 28)
    }
}
