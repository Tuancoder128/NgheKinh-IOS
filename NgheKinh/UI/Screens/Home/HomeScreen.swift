import SwiftUI
import UIKit

/// Bài tụng dở: phần đã tụng, tên phần (quyển, phẩm…) đang tụng và số phút tụng nốt ước tính.
struct ResumeChant: Equatable {
    let chant: Chant
    let fraction: Double
    /// nil khi bài không chia phần hay chưa chia dòng xong.
    let partTitle: String?
    /// Theo nhịp người tụng đang chọn; nil khi chưa đếm xong số chữ của bài.
    let minutesLeft: Double?
}

/// Thẻ Hôm nay đầu Trang chủ: hôm nay âm lịch ngày mấy và nên tụng bài gì, bài đang tụng dở, công phu.
struct HomeToday {
    /// Ngày âm lịch, như "Mùng 1 tháng 10 · Bính Ngọ".
    let lunarDate: String
    /// Ngày rằm, mùng 1, ngày vía: tên ngày; ngày thường: rằm hay mùng 1 sắp tới.
    let title: String
    /// Bài nên tụng hôm nay, kèm vì sao nên tụng; nil với ngày thường.
    let suggestion: (chant: Chant, reason: String)?
    /// Bài tụng dở gần nhất; nil khi không có.
    let resume: ResumeChant?
    let practice: PracticeSummary
}

extension HomeToday {
    @MainActor
    static func make(catalog: Catalog, userData: UserDataStore, chantLengths: ChantLengths) -> HomeToday {
        let date = LocalDate.today()
        let chants = Dictionary(catalog.standaloneChants.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let special = specialDayOf(date)
        let minutes = chantLengths.minutes(userData.chantPace)
        // Chỗ tụng dở lưu theo thứ tự mới nhất trước.
        let resume = userData.chantProgress.entries.lazy.compactMap { entry -> ResumeChant? in
            guard let chant = chants[entry.key] else { return nil }
            let saved = entry.value
            let part = chantLengths.partTitles[entry.key]?.at(saved.line) ?? nil
            return ResumeChant(
                chant: chant,
                fraction: saved.fraction,
                partTitle: part?.readableTitle(),
                minutesLeft: minutes[entry.key].map { $0 * (1 - saved.fraction) }
            )
        }.first
        return HomeToday(
            lunarDate: lunarShortLabel(date),
            title: special?.title ?? nextMoonDayLabel(date),
            suggestion: special.flatMap { day in chants[day.suggestedChantId].map { (chant: $0, reason: day.reason) } },
            resume: resume,
            practice: userData.practiceLog.practiceSummary(today: date)
        )
    }
}

/**
 Trang chủ: việc của hôm nay và kho kinh để chọn, từ trên xuống:
 1. Hôm nay: ảnh bìa và lời chào; thẻ "Hôm nay" gom ngày âm lịch, bài nên tụng, bài đang tụng dở (chạm một lần là tụng
    tiếp) và công phu (số ngày tụng liên tiếp, bấm vào xem lịch tháng).
 2. Chủ đề nghe kinh: hàng thẻ cuộn ngang.
 3. Đọc và tụng theo lời: bài tụng, văn khấn. Để ngay trên, người lớn tuổi mở app là thấy.
 4. Nghe và xem: video nổi bật, gợi ý, chuyên đề, kênh YouTube.

 Bài đang nghe dở, bài đã lưu, bài nghe gần đây nằm ở tab Của tôi, không lặp lại ở đây.
 */
struct HomeScreen: View {
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var catalogStore: CatalogStore
    @EnvironmentObject private var userData: UserDataStore
    @EnvironmentObject private var player: PlayerController
    @EnvironmentObject private var chantLengths: ChantLengths
    @State private var showPractice = false

    var body: some View {
        let catalog = catalogStore.catalog
        let today = HomeToday.make(catalog: catalog, userData: userData, chantLengths: chantLengths)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                HomeHeader()
                if catalogStore.isLoaded {
                    TodayPanel(
                        today: today,
                        onOpenChant: { router.push(.chant($0, resume: false)) },
                        onResumeChant: { router.push(.chant($0, resume: true)) },
                        onOpenPractice: { showPractice = true }
                    )
                }
                // Chủ đề nghe kinh: hàng thẻ cuộn ngang, ngay dưới thẻ Hôm nay.
                SectionHeader(title: "Chủ đề")
                CategoryRow(
                    categories: categories(catalog),
                    onOpenCategory: { router.push(.category($0)) },
                    // Chủ đề gồm video: mở trình phát chính thức của YouTube, video tự phát.
                    onOpenVideos: { router.push(.youTubePlaylist($0)) }
                )
                readingSections(catalog)
                listeningSections(catalog)
                Button {
                    router.select(.settings)
                } label: {
                    Text("Nguồn nội dung & bản quyền (\(catalog.sources.count) nguồn)").appFont(.labelLarge)
                }
                .appStyle(.text, minHeight: 44, horizontalPadding: 12)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            .padding(.bottom, 24)
        }
        .screenBackdrop()
        .sheet(isPresented: $showPractice) {
            PracticeSheet(practice: today.practice, onDismiss: { showPractice = false })
        }
    }

    /// Đọc và tụng theo lời: bài tụng, văn khấn.
    @ViewBuilder
    private func readingSections(_ catalog: Catalog) -> some View {
        let chants = catalog.standaloneChants.toChantItems(userData.chantProgress,
                                                           minutes: chantLengths.minutes(userData.chantPace))
        if !chants.isEmpty {
            SectionHeader(title: "Tụng kinh")
            ForEach(chants) { item in
                ChantCard(item: item) { router.push(.chant(item.chant.id, resume: false)) }
            }
        }
        if !catalog.prayers.isEmpty {
            SectionHeader(title: "Văn khấn", subtitle: "Chọn bài theo nơi lễ, bấm vào để đọc")
            ForEach(catalog.prayers) { prayer in
                PrayerCard(prayer: prayer) { router.push(.prayer(prayer.id)) }
            }
        }
    }

    /// Nghe và xem: video nổi bật, gợi ý, chuyên đề, kênh YouTube. Bài đã nghe nằm ở tab Của tôi.
    @ViewBuilder
    private func listeningSections(_ catalog: Catalog) -> some View {
        ForEach(catalog.highlights) { highlight in
            HighlightCard(highlight: highlight) { router.push(.youTubePlaylist(highlight.id)) }
                .padding(.top, 16)
        }
        let featured = featuredTracks(catalog)
        if !featured.isEmpty {
            SectionHeader(title: "Gợi ý cho bạn")
            ForEach(featured) { item in
                TrackRow(
                    item: item,
                    onTap: { container.playAndOpen(featured.map(\.track), index: featured.firstIndex(of: item) ?? 0) },
                    onToggleFavorite: { container.toggleFavorite(item.track.id) }
                )
            }
        }
        // Bìa chuyên đề (các đời Pháp chủ); bài giảng của từng vị nằm trong màn hình chuyên đề.
        ForEach(catalog.spotlights.filter { !$0.people.isEmpty }) { spotlight in
            SpotlightBanner(spotlight: spotlight) { router.push(.spotlight(spotlight.id)) }
                .padding(.top, 12)
        }
        ForEach(youtubeChannels(catalog)) { channel in
            YouTubeChannelHeader(name: channel.name)
            PlaylistRow(playlists: channel.playlists) { router.push(.youTubePlaylist($0)) }
        }
    }

    // MARK: - Dữ liệu

    /// Mục và kênh của các vị có trang trong chuyên đề: nằm ở màn hình chuyên đề, không lặp lại ở Trang chủ.
    private func spotlightTeachers(_ catalog: Catalog) -> [Teacher] {
        let ids = Set(catalog.spotlights.flatMap { spotlight in spotlight.people.compactMap(\.teacherId) })
        return catalog.teachers.filter { ids.contains($0.id) }
    }

    private func categories(_ catalog: Catalog) -> [CategoryItem] {
        let teacherCategories = Set(spotlightTeachers(catalog).flatMap(\.categoryIds))
        return catalog.categories.filter { !teacherCategories.contains($0.id) }.map { catalog.categoryItem($0) }
    }

    private func youtubeChannels(_ catalog: Catalog) -> [YouTubeChannel] {
        let teacherChannels = Set(spotlightTeachers(catalog).flatMap(\.youtubeChannelIds))
        return catalog.youtubeChannels.filter { !teacherChannels.contains($0.id) }
    }

    /// Bài kinh gợi ý nghe, chỉ gồm bài chưa nghe: bài đã nghe, đang nghe dở nằm ở tab Của tôi.
    private func featuredTracks(_ catalog: Catalog) -> [TrackItem] {
        let listened = Set(userData.recents)
        return catalog.tracks
            .filter { $0.featured && !listened.contains($0.id) && !userData.positions.contains($0.id) }
            .toTrackItems(catalog, favorites: userData.favorites, positions: userData.positions,
                          nowPlaying: player.nowPlaying)
    }
}

/**
 Ảnh bìa đầu Trang chủ: Đức Phật thiền định dưới cội Bồ-đề, kèm ngày hôm nay và lời chào. Chữ trắng nằm trên phần tán
 cây tối (có thêm lớp tối mờ cho dễ đọc), dưới chữ là dung nhan Đức Phật, không bị che; phần cuối ảnh mờ dần tới trong
 suốt, để ảnh hoà vào nền phía sau ở cả giao diện sáng lẫn tối.
 */
private struct HomeHeader: View {
    /// Chiều cao ảnh bìa: đủ thấy cả hào quang và dung nhan Đức Phật, mà thẻ "Hôm nay" vẫn hiện ngay dưới.
    private static let height: CGFloat = 360
    private static let imageSize = UIImage(named: "HeroBuddha")?.size ?? CGSize(width: 3, height: 4)

    var body: some View {
        ZStack(alignment: .topLeading) {
            GeometryReader { geometry in
                let natural = Self.imageSize
                let scale = max(geometry.size.width / natural.width, geometry.size.height / natural.height)
                let drawn = CGSize(width: natural.width * scale, height: natural.height * scale)
                // Lấy phần từ tán cây tới tay Đức Phật: dung nhan nằm ngay dưới lời chào.
                Image("HeroBuddha")
                    .resizable()
                    .frame(width: drawn.width, height: drawn.height)
                    .offset(x: (geometry.size.width - drawn.width) / 2, y: -(drawn.height - geometry.size.height) * 0.275)
            }
            .clipped()
            .mask(
                LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.72),
                                       .init(color: .clear, location: 1)],
                               startPoint: .top, endPoint: .bottom)
            )
            .accessibilityLabel("Đức Phật thiền định dưới cội Bồ-đề")
            LinearGradient(stops: [.init(color: .black.opacity(0.55), location: 0), .init(color: .clear, location: 0.35)],
                           startPoint: .top, endPoint: .bottom)
                .allowsHitTesting(false)
            VStack(alignment: .leading, spacing: 0) {
                Text(todayLabel()).appFont(.labelLarge).foregroundColor(.white.opacity(0.9))
                Text(greeting()).appFont(.headlineMedium).foregroundColor(.white).padding(.top, 4)
                Text("Nghe kinh mỗi ngày, tâm thêm an lạc").appFont(.bodyMedium).foregroundColor(.white.opacity(0.9))
            }
            .shadow(color: .black.opacity(0.6), radius: 4, x: 0, y: 2)
            .padding(.horizontal, 20)
            .padding(.top, 16)
        }
        .frame(height: Self.height)
        .frame(maxWidth: .infinity)
    }
}

/**
 Thẻ "Hôm nay" ở đầu Trang chủ, gom việc của hôm nay vào một chỗ, từ trên xuống: ngày âm lịch, bài nên tụng kèm nút
 "Tụng ngay" (ngày rằm, mùng 1, ngày vía) hay còn mấy ngày nữa tới rằm, mùng 1; bài đang tụng dở gần nhất (chạm một lần
 là tụng tiếp ngay chỗ dở); công phu (số ngày tụng liên tiếp; chạm vào thì xem lịch công phu tháng này).

 Bài đang tụng dở cũng là bài nên tụng hôm nay thì chỉ còn nút "Tụng ngay": màn tụng tự hỏi tụng tiếp hay tụng từ đầu.
 */
private struct TodayPanel: View {
    let today: HomeToday
    let onOpenChant: (String) -> Void
    let onResumeChant: (String) -> Void
    let onOpenPractice: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        let suggestion = today.suggestion
        let resume = today.resume.flatMap { $0.chant.id == suggestion?.chant.id ? nil : $0 }
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "calendar").font(.system(size: 17)).foregroundColor(colors.primary)
                Text(today.lunarDate).appFont(.titleSmall).foregroundColor(colors.primary)
            }
            Text(today.title).appFont(.titleLarge, weight: .bold).foregroundColor(colors.onSurface).padding(.top, 6)
            if let suggestion {
                Text("Nên tụng \(suggestion.chant.title), \(suggestion.reason).")
                    .appFont(.bodyLarge)
                    .foregroundColor(colors.onSurface)
                    .padding(.top, 2)
                Button { onOpenChant(suggestion.chant.id) } label: {
                    IconLabel(systemImage: "play.fill", title: "Tụng ngay", style: .titleMedium)
                }
                .appStyle(.filled, minHeight: 52, fullWidth: true)
                .padding(.top, 12)
            }
            if let resume {
                ResumeRow(resume: resume) { onResumeChant(resume.chant.id) }.padding(.top, 12)
            }
            Rectangle().fill(colors.outlineVariant).frame(height: 1).padding(.top, 14).padding(.bottom, 4)
            PracticeRow(practice: today.practice, onTap: onOpenPractice)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(colors.surfaceContainerLow))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(colors.primary, lineWidth: 2))
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
    }
}

/**
 Hàng "Tụng tiếp" bài đang tụng dở gần nhất: nút phát giữa vòng tròn tiến độ; dòng "Tụng tiếp chỗ đang dở" đậm, màu
 vàng để người lớn tuổi nhận ra ngay; tên bài chữ to; phần đang tụng và thời gian tụng nốt. Chạm vào đâu trên hàng cũng
 tụng tiếp ngay chỗ dở.
 */
private struct ResumeRow: View {
    let resume: ResumeChant
    let onTap: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                ProgressPlay(fraction: resume.fraction)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Tụng tiếp chỗ đang dở").appFont(.titleMedium, weight: .bold).foregroundColor(colors.primary)
                    Text(resume.chant.title)
                        .appFont(.titleLarge)
                        .foregroundColor(colors.onSurface)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    ResumeDetail(resume: resume)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(colors.surfaceContainerHigh))
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(PressableStyle())
    }
}

/**
 "Phẩm thứ Mười Ba · còn khoảng 25 phút" trên một hàng; không vừa một hàng thì thời gian còn lại xuống hàng dưới, tên
 phần dài quá thì cắt bớt. Chưa biết cả hai thì ghi đã tụng được bao nhiêu.
 */
private struct ResumeDetail: View {
    let resume: ResumeChant
    @Environment(\.appColors) private var colors

    var body: some View {
        let left = resume.minutesLeft.map { "còn \(approxDurationLabel($0))" }
        Group {
            if let part = resume.partTitle, let left {
                ViewThatFits(in: .horizontal) {
                    Text("\(part) · \(left)").lineLimit(1).fixedSize(horizontal: true, vertical: false)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(part).lineLimit(1)
                        Text(left.capitalizedFirst())
                    }
                }
            } else if let part = resume.partTitle {
                Text(part).lineLimit(1)
            } else if let left {
                Text(left.capitalizedFirst()).lineLimit(1)
            } else {
                Text("Đã tụng \(percentLabel(resume.fraction))")
            }
        }
        .appFont(.bodyMedium)
        .foregroundColor(colors.onSurfaceVariant)
    }
}

/// Nút phát giữa vòng tròn tiến độ: cung vàng là phần đã tụng, mới tụng chút ít cũng thấy một chấm ở đỉnh vòng.
private struct ProgressPlay: View {
    let fraction: Double
    @Environment(\.appColors) private var colors

    var body: some View {
        ZStack {
            Circle().fill(colors.primary.opacity(0.14)).frame(width: 40, height: 40)
            Circle().stroke(colors.primary.opacity(0.22), lineWidth: 4)
            Circle()
                .trim(from: 0, to: CGFloat(fraction.clamped(0.015, 1)))
                .stroke(colors.primary, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Image(systemName: "play.fill").font(.system(size: 22)).foregroundColor(colors.primary)
        }
        .padding(2)
        .frame(width: 56, height: 56)
        .accessibilityLabel("Đã tụng \(percentLabel(fraction))")
    }
}

/// Chữ nâu đậm trên nền vàng practiceGold, như số ngày trong ô vàng của lịch công phu.
private let onPracticeGold = Color(argb: 0xFF3A_2208)

/**
 Hàng công phu cuối thẻ Hôm nay: số ngày tụng liên tiếp trong ô tròn vàng, và hôm nay đã tụng chưa. Chạm vào đâu trên
 hàng cũng mở lịch công phu tháng này.
 */
private struct PracticeRow: View {
    let practice: PracticeSummary
    let onTap: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Text("\(practice.streak)")
                    .appFont(.titleLarge, weight: .bold)
                    .foregroundColor(practice.streak > 0 ? onPracticeGold : colors.onSurfaceVariant)
                    .padding(.horizontal, 6)
                    .frame(minWidth: 44, minHeight: 44)
                    .background(Capsule().fill(practice.streak > 0 ? practiceGold : colors.surfaceContainerHighest))
                VStack(alignment: .leading, spacing: 0) {
                    Text("ngày tụng liên tiếp").appFont(.titleMedium, weight: .semibold).foregroundColor(colors.onSurface)
                    HStack(spacing: 5) {
                        Image(systemName: practice.practicedToday ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 14))
                            .foregroundColor(practice.practicedToday ? colors.tertiary : colors.onSurfaceVariant)
                        Text(practice.practicedToday ? "Hôm nay đã tụng"
                             : (practice.streak > 0 ? "Hôm nay chưa tụng" : "Tụng hôm nay để bắt đầu"))
                            .appFont(.bodyMedium)
                            .foregroundColor(colors.onSurfaceVariant)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").foregroundColor(colors.onSurfaceVariant)
            }
            .frame(minHeight: 56)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityHint("Xem lịch công phu")
    }
}

/**
 Lịch công phu tháng này, mở từ hàng công phu trong thẻ Hôm nay ở Trang chủ (và ở tab Của tôi). Bảng cùng màu nâu trầm
 với lịch nên liền một khối, và mở hẳn lên luôn để thấy cả thẻ tổng kết dưới lịch.
 */
struct PracticeSheet: View {
    let practice: PracticeSummary
    let onDismiss: () -> Void

    var body: some View {
        ScrollView {
            PracticeCalendar(summary: practice, onClose: onDismiss)
                .padding(.top, 12)
                .padding(.bottom, 8)
        }
        .appSheetBackground(practicePanelColor)
        .presentationDetents([.large])
    }
}
