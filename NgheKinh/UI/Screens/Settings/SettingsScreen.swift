import SwiftUI
import UIKit
import UserNotifications

/// Các giờ nhắc hay dùng: sáng sớm, trưa và buổi tối.
private let reminderTimes: [(hour: Int, minute: Int)] = [(5, 0), (6, 0), (12, 0), (19, 0), (20, 0), (21, 0)]

/**
 Tab Cài đặt: cỡ chữ (đầu tiên, để người lớn tuổi mở Cài đặt là thấy ngay chỗ chỉnh chữ), giao diện sáng tối, nhắc tụng
 kinh, người tụng người khấn, danh mục kinh, rồi nguồn nội dung và bản quyền.
 */
struct SettingsScreen: View {
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var catalogStore: CatalogStore
    @EnvironmentObject private var userData: UserDataStore
    @EnvironmentObject private var network: NetworkMonitor
    @Environment(\.appColors) private var colors
    @State private var refreshing = false

    var body: some View {
        let catalog = catalogStore.catalog
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                TextSizeCard(size: userData.appTextSize, onSelect: { userData.setAppTextSize($0) })
                SettingsCard(title: "Giao diện") {
                    FlowLayout(spacing: 8, lineSpacing: 8) {
                        ForEach(ThemeMode.allCases, id: \.self) { mode in
                            ChoiceChip(label: mode.label, selected: userData.themeMode == mode, minHeight: 44,
                                       style: .titleSmall) {
                                userData.setThemeMode(mode)
                            }
                        }
                    }
                }
                ReminderCard(settings: userData.reminder, onChange: { changeReminder($0) })
                PrayerProfileCard(profile: userData.prayerProfile) { field, value in
                    userData.updatePrayerProfile { $0.with(field, value) }
                }
                catalogCard(catalog)
                Text("Nguồn nội dung").appFont(.titleLarge).foregroundColor(colors.onSurface).padding(.top, 8)
                Text("Audio thuộc quyền của các chùa, tu viện và người tụng. Bài nào cũng phát thẳng từ nơi lưu trữ gốc," +
                     " ghi rõ nguồn và không thu phí.")
                    .appFont(.bodyMedium)
                    .foregroundColor(colors.onSurfaceVariant)
                ForEach(catalog.sources) { source in
                    SourceCard(source: source, counts: counts(source, catalog))
                }
                if !catalog.youtubeChannels.isEmpty {
                    Text("Kênh YouTube").appFont(.titleLarge).foregroundColor(colors.onSurface).padding(.top, 8)
                    ForEach(catalog.youtubeChannels) { channel in
                        YouTubeChannelCard(channel: channel)
                    }
                }
                let curated = curatedVideos(catalog)
                if !curated.isEmpty {
                    Text("Video tuyển chọn").appFont(.titleLarge).foregroundColor(colors.onSurface).padding(.top, 8)
                    ForEach(curated, id: \.name) { item in
                        CuratedVideosCard(name: item.name, videoCount: item.videoCount, channels: item.channels)
                    }
                }
                Text("Phiên bản \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")")
                    .appFont(.bodyMedium)
                    .foregroundColor(colors.onSurfaceVariant)
                    .padding(.top, 8)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 32)
        }
        .screenBackdrop()
    }

    private func catalogCard(_ catalog: Catalog) -> some View {
        SettingsCard(title: "Danh mục kinh") {
            Text("\(catalog.tracks.count) bài · \(catalog.categories.count) chủ đề").appFont(.bodyMedium)
                .foregroundColor(colors.onSurface)
            if let updatedAt = catalog.updatedAt {
                Text("Cập nhật ngày \(updatedAt)").appFont(.bodyMedium).foregroundColor(colors.onSurfaceVariant)
            }
            if catalogStore.canRefresh {
                Button { refreshCatalog() } label: {
                    IconLabel(systemImage: "arrow.clockwise", title: refreshing ? "Đang cập nhật…" : "Cập nhật danh mục")
                }
                .appStyle(.outlined, minHeight: 44)
                .disabled(refreshing)
                .padding(.top, 8)
            }
        }
    }

    /// Đổi cài đặt nhắc tụng kinh và hẹn lại giờ nhắc ngay; bật nhắc thì xin quyền hiện thông báo.
    private func changeReminder(_ next: ReminderSettings) {
        let wasEnabled = userData.reminder.enabled
        userData.setReminder(next)
        Task {
            if next.enabled && !wasEnabled { _ = await container.reminders.requestPermission() }
            container.reminders.reschedule()
        }
    }

    private func refreshCatalog() {
        guard !refreshing else { return }
        refreshing = true
        Task {
            let ok = await catalogStore.refresh()
            refreshing = false
            if ok {
                container.messages.showText("Đã cập nhật danh mục kinh")
            } else if !network.onlineNow {
                container.messages.showText(
                    "Điện thoại đang không có mạng nên chưa cập nhật được. Bác bật Wi-Fi hoặc 4G rồi thử lại nhé.",
                    long: true
                )
            } else {
                container.messages.showText("Chưa cập nhật được, thử lại sau")
            }
        }
    }

    /// Số bài nghe, bài tụng và số bài audio có lời chạy theo, lấy từ nguồn [source].
    private func counts(_ source: Source, _ catalog: Catalog) -> String {
        let trackCount = catalog.tracks.filter { $0.sourceId == source.id }.count
        let chants = catalog.chants.filter { $0.sourceId == source.id }
        // Lời gắn với audio không hiện trong mục Tụng kinh nên đếm riêng.
        let chantCount = chants.filter { $0.trackIds.isEmpty }.count
        let lyricsTrackCount = chants.filter { !$0.trackIds.isEmpty }.reduce(0) { $0 + $1.trackIds.count }
        // Nguồn chỉ có lời (bản dịch kinh) thì không ghi "0 bài".
        return [
            trackCount > 0 || chantCount + lyricsTrackCount == 0 ? "\(trackCount) bài" : nil,
            chantCount > 0 ? "\(chantCount) bài tụng" : nil,
            lyricsTrackCount > 0 ? "lời cho \(lyricsTrackCount) bài" : nil,
        ].compactMap { $0 }.joined(separator: " · ")
    }

    /// Video tự chọn của một vị thầy (gom từ nhiều kênh), hay video nổi bật: ghi đủ tên các kênh để rõ bản quyền.
    private func curatedVideos(_ catalog: Catalog) -> [(name: String, videoCount: Int, channels: [String])] {
        var items: [(name: String, videoCount: Int, channels: [String])] = []
        for teacher in catalog.teachers {
            let videos = teacher.playlists.flatMap(\.videos)
            guard !videos.isEmpty else { continue }
            var channels: [String] = []
            for channel in videos.compactMap(\.channel) where !channels.contains(channel) { channels.append(channel) }
            items.append((name: teacher.name, videoCount: videos.count, channels: channels))
        }
        for highlight in catalog.highlights {
            if let channel = highlight.video.channel {
                items.append((name: highlight.title, videoCount: 1, channels: [channel]))
            }
        }
        return items
    }
}

/// Một thẻ của tab Cài đặt: tên thẻ rồi nội dung.
private struct SettingsCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).appFont(.titleMedium).foregroundColor(colors.onSurface).padding(.bottom, 8)
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(colors.surfaceContainerLow))
    }
}

/**
 Thẻ "Cỡ chữ" đầu tab Cài đặt: nền vàng, viền đậm, chữ "Aa" to, để người lớn tuổi nhận ra ngay chỗ chỉnh chữ. Hai nút to
 "Nhỏ hơn", "To hơn" đổi từng nấc; hàng chữ "A" to dần bên trên cho thấy đang ở nấc nào, chạm vào một chữ để chọn thẳng
 nấc đó. Chữ cả app đổi ngay khi bấm.
 */
private struct TextSizeCard: View {
    let size: AppTextSize
    let onSelect: (AppTextSize) -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        let levels = AppTextSize.allCases
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 14) {
                // Biểu tượng cỡ cố định, không to theo cỡ chữ đang chọn.
                Text("Aa")
                    .font(.system(size: 24, weight: .bold, design: .serif))
                    .foregroundColor(colors.onPrimary)
                    .frame(width: 56, height: 56)
                    .background(Circle().fill(colors.primary))
                VStack(alignment: .leading, spacing: 0) {
                    Text("Cỡ chữ").appFont(.headlineSmall)
                    (Text("Đang chọn: ") + Text(size.label).bold()).appFont(.titleMedium)
                }
            }
            HStack(spacing: 8) {
                ForEach(levels, id: \.self) { level in
                    let selected = level == size
                    Button { onSelect(level) } label: {
                        Text("A")
                            .font(.system(size: CGFloat(16 + 5 * level.index), weight: .bold))
                            .foregroundColor(selected ? colors.onPrimary : colors.onSurface)
                            .padding(.bottom, 10)
                            .frame(maxWidth: .infinity, minHeight: 64, alignment: .bottom)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(selected ? colors.primary : colors.surface))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(selected ? colors.primary : colors.outline, lineWidth: 1))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Cỡ chữ \(level.label)")
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.top, 16)
            HStack(spacing: 12) {
                StepButton(symbol: "A−", symbolSize: 22, label: "Nhỏ hơn", filled: false,
                           enabled: size != levels.first) {
                    onSelect(levels[max(size.index - 1, 0)])
                }
                StepButton(symbol: "A+", symbolSize: 30, label: "To hơn", filled: true,
                           enabled: size != levels.last) {
                    onSelect(levels[min(size.index + 1, levels.count - 1)])
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 12)
            Text("Chữ trong cả ứng dụng đổi ngay khi bấm.").appFont(.bodyLarge).padding(.top, 10)
        }
        .foregroundColor(colors.onPrimaryContainer)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(colors.primaryContainer))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(colors.primary, lineWidth: 2))
    }
}

/// Nút đổi cỡ chữ một nấc: "A−" hay "A+" to, tên nút bên dưới; cao, rộng để người lớn tuổi dễ bấm.
private struct StepButton: View {
    let symbol: String
    let symbolSize: CGFloat
    let label: String
    let filled: Bool
    let enabled: Bool
    let action: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        Button(action: action) {
            VStack(spacing: 0) {
                // Ô cao cố định cho "A−" nhỏ và "A+" lớn, để hai nút cao bằng nhau.
                Text(symbol).font(.system(size: symbolSize, weight: .bold)).frame(height: 40)
                Text(label).appFont(.titleMedium, weight: .bold)
            }
            .foregroundColor(filled ? colors.onPrimary : colors.primary)
            .padding(.horizontal, 8)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .frame(minHeight: 76)
            .background(shape.fill(filled ? colors.primary : colors.surface))
            .overlay(shape.strokeBorder(filled ? Color.clear : colors.primary, lineWidth: 2))
            .contentShape(shape)
        }
        .buttonStyle(PressableStyle())
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
    }
}

/**
 Nhắc tụng kinh: nhắc mỗi ngày, nhắc ngày rằm, mùng 1, ngày vía, và giờ nhắc (chọn nhanh vài giờ hay dùng, hoặc chọn
 giờ khác). Điện thoại chưa cho hiện thông báo thì có nút mở Cài đặt của iPhone để bật.
 */
private struct ReminderCard: View {
    let settings: ReminderSettings
    let onChange: (ReminderSettings) -> Void
    @Environment(\.appColors) private var colors
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @State private var pickingTime = false
    @State private var notificationsAllowed = true

    var body: some View {
        SettingsCard(title: "Nhắc tụng kinh") {
            SwitchRow(title: "Nhắc mỗi ngày", description: "Tới giờ thì nhắc tụng kinh, kèm bài đang tụng dở.",
                      titleStyle: .bodyLarge, verticalPadding: 8, isOn: binding(\.daily))
            SwitchRow(title: "Nhắc ngày rằm, mùng 1, ngày vía",
                      description: "Vía Bồ Tát Địa Tạng (30/7), vía Phật Dược Sư (30/9), vía Phật A Di Đà (17/11 âm" +
                          " lịch), kèm bài kinh hợp ngày.",
                      titleStyle: .bodyLarge, verticalPadding: 8, isOn: binding(\.specialDays))
            if settings.enabled {
                Text("Giờ nhắc: \(timeLabel(settings.hour, settings.minute))").appFont(.titleSmall)
                    .foregroundColor(colors.onSurface).padding(.top, 8)
                FlowLayout(spacing: 8, lineSpacing: 8) {
                    ForEach(reminderTimes, id: \.hour) { time in
                        ChoiceChip(label: timeLabel(time.hour, time.minute),
                                   selected: settings.hour == time.hour && settings.minute == time.minute) {
                            var next = settings
                            next.hour = time.hour
                            next.minute = time.minute
                            onChange(next)
                        }
                    }
                    ChoiceChip(label: "Giờ khác…",
                               selected: !reminderTimes.contains { $0.hour == settings.hour && $0.minute == settings.minute }) {
                        pickingTime = true
                    }
                }
                .padding(.top, 4)
                if !notificationsAllowed {
                    Text("Điện thoại đang chặn thông báo của Nghe Kinh nên chưa nhắc được. Bác bấm nút dưới, chọn" +
                         " \"Thông báo\" rồi bật \"Cho phép thông báo\".")
                        .appFont(.bodyMedium)
                        .foregroundColor(colors.error)
                        .padding(.top, 8)
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    } label: {
                        IconLabel(systemImage: "bell.badge", title: "Bật thông báo")
                    }
                    .appStyle(.outlined, minHeight: 44)
                    .padding(.top, 4)
                }
            }
        }
        .sheet(isPresented: $pickingTime) {
            ReminderTimeSheet(hour: settings.hour, minute: settings.minute) { hour, minute in
                var next = settings
                next.hour = hour
                next.minute = minute
                onChange(next)
            }
        }
        .task(id: settings) { await checkNotifications() }
        .onChange(of: scenePhase) { phase in
            // Đọc lại khi quay về từ Cài đặt của iPhone: người dùng có thể vừa bật thông báo.
            if phase == .active { Task { await checkNotifications() } }
        }
    }

    private func checkNotifications() async {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        notificationsAllowed = status != .denied
    }

    private func binding(_ keyPath: WritableKeyPath<ReminderSettings, Bool>) -> Binding<Bool> {
        Binding(
            get: { settings[keyPath: keyPath] },
            set: { value in
                var next = settings
                next[keyPath: keyPath] = value
                onChange(next)
            }
        )
    }
}

/// Chọn giờ nhắc khác các giờ hay dùng: bánh xe giờ, phút to, nút "Xong".
private struct ReminderTimeSheet: View {
    let onDone: (Int, Int) -> Void
    @State private var time: Date
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appColors) private var colors

    init(hour: Int, minute: Int, onDone: @escaping (Int, Int) -> Void) {
        self.onDone = onDone
        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        _time = State(initialValue: Calendar.current.date(from: components) ?? Date())
    }

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "Giờ nhắc tụng kinh", onClose: { dismiss() })
            DatePicker("Giờ nhắc", selection: $time, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .environment(\.locale, Locale(identifier: "vi_VN"))
                .frame(maxWidth: .infinity)
            Button {
                let parts = Calendar.current.dateComponents([.hour, .minute], from: time)
                onDone(parts.hour ?? 19, parts.minute ?? 0)
                dismiss()
            } label: {
                Text("Xong").appFont(.titleMedium)
            }
            .appStyle(.filled, minHeight: 52, fullWidth: true)
            .padding(20)
        }
        .appSheetBackground(colors.surfaceContainerLow)
        .presentationDetents([.medium])
    }
}

/**
 Người tụng, người khấn: họ tên, năm sinh, nơi ở (cùng pháp danh, thầy chủ lễ không bắt buộc) app điền vào văn khấn và
 các chỗ trống trong lời kinh. Chạm vào một dòng để nói (hay gõ) điều đó, hay bấm "Nói lần lượt" để được hỏi từng điều
 như ở văn khấn; chưa có thì trong bài là ô vàng nhắc tự nói.
 */
private struct PrayerProfileCard: View {
    let profile: PrayerProfile
    let onChange: (PrayerBlank, String) -> Void
    @Environment(\.appColors) private var colors
    @State private var request: PrayerFieldRequest?

    var body: some View {
        SettingsCard(title: "Người tụng, người khấn") {
            Text("Họ tên, năm sinh, nơi ở lưu ở đây sẽ có sẵn trong các bài văn khấn và bài sám. Chưa lưu thì trong bài" +
                 " là chỗ tô vàng để bác tự đọc.")
                .appFont(.bodyMedium)
                .foregroundColor(colors.onSurfaceVariant)
            ForEach(personFields + optionalPersonFields) { field in
                ProfileRow(
                    title: optionalPersonFields.contains(field) ? "\(field.title) (không bắt buộc)" : field.title,
                    value: profile.field(field)
                ) {
                    request = .forField(field, guided: false)
                }
            }
            Button {
                request = .forField(.name, guided: true)
            } label: {
                IconLabel(systemImage: "mic.fill", title: "Nói lần lượt từng điều")
            }
            .appStyle(.outlined, minHeight: 44)
            .padding(.top, 4)
        }
        .sheet(item: $request) { request in
            PrayerFieldSheet(
                request: request,
                value: { profile.field($0) },
                onSave: onChange,
                onDismiss: { self.request = nil }
            )
        }
    }
}

/// Một dòng của thẻ người tụng, người khấn: tên ô, chữ đã lưu (hay "Chưa có"), và "Sửa"/"Thêm" ở bên phải.
private struct ProfileRow: View {
    let title: String
    let value: String
    let onTap: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).appFont(.bodyLarge).foregroundColor(colors.onSurface)
                    Text(value.isEmpty ? "Chưa có" : value)
                        .appFont(.titleMedium)
                        .foregroundColor(value.isEmpty ? colors.onSurfaceVariant : colors.onSurface)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(value.isEmpty ? "Thêm" : "Sửa").appFont(.labelLarge).foregroundColor(colors.primary)
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }
}

private struct SourceCard: View {
    let source: Source
    let counts: String
    @Environment(\.appColors) private var colors
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(source.name).appFont(.titleMedium).foregroundColor(colors.onSurface)
            Text(counts).appFont(.labelLarge).foregroundColor(colors.primary)
            if let description = source.description {
                Text(description).appFont(.bodyMedium).foregroundColor(colors.onSurfaceVariant).padding(.top, 4)
            }
            HStack(spacing: 6) {
                Image(systemName: "c.circle").font(.system(size: 15)).foregroundColor(colors.onSurfaceVariant)
                Text(source.license ?? "Chưa ghi giấy phép")
                    .appFont(.bodyMedium)
                    .foregroundColor(source.license != nil ? colors.onSurface : colors.error)
            }
            .padding(.top, 8)
            if let note = source.note {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle.fill").font(.system(size: 15))
                    Text(note).appFont(.bodyMedium)
                }
                .foregroundColor(colors.onErrorContainer)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(colors.errorContainer))
                .padding(.top, 8)
            }
            HStack(spacing: 4) {
                if let url = source.url.flatMap(URL.init(string:)) {
                    Button { openURL(url) } label: { IconLabel(systemImage: "link", title: "Trang nguồn") }
                        .appStyle(.text, minHeight: 44, horizontalPadding: 12)
                }
                if let url = source.licenseUrl.flatMap(URL.init(string:)) {
                    Button { openURL(url) } label: { Text("Xem giấy phép").appFont(.labelLarge) }
                        .appStyle(.text, minHeight: 44, horizontalPadding: 12)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(colors.surfaceContainerLow))
    }
}

private struct YouTubeChannelCard: View {
    let channel: YouTubeChannel
    @Environment(\.appColors) private var colors
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(channel.name).appFont(.titleMedium).foregroundColor(colors.onSurface)
            Text("\(channel.playlists.count) playlist").appFont(.labelLarge).foregroundColor(colors.primary)
            Text("Phát bằng trình phát chính thức của YouTube, chỉ phát khi đang hiện trên màn hình. Bản quyền video" +
                 " thuộc chủ kênh.")
                .appFont(.bodyMedium)
                .foregroundColor(colors.onSurfaceVariant)
                .padding(.top, 4)
            if let url = URL(string: channel.url) {
                Button { openURL(url) } label: { IconLabel(systemImage: "link", title: "Mở kênh") }
                    .appStyle(.text, minHeight: 44, horizontalPadding: 12)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(colors.surfaceContainerLow))
    }
}

private struct CuratedVideosCard: View {
    let name: String
    let videoCount: Int
    let channels: [String]
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name).appFont(.titleMedium).foregroundColor(colors.onSurface)
            Text("\(videoCount) video từ \(channels.count) kênh YouTube").appFont(.labelLarge).foregroundColor(colors.primary)
            Text("Phát bằng trình phát chính thức của YouTube, chỉ phát khi đang hiện trên màn hình. Bản quyền video" +
                 " thuộc các kênh: \(channels.joined(separator: ", ")).")
                .appFont(.bodyMedium)
                .foregroundColor(colors.onSurfaceVariant)
                .padding(.top, 4)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(colors.surfaceContainerLow))
    }
}
