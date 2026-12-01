import SwiftUI

/**
 Tụng một bài kinh với chữ to. Bấm "Tự chạy": đếm ngược 3-2-1 rồi chữ tự chạy theo nhịp, không cần audio hay mạng, tới
 dấu chuông thì thỉnh chuông. Bấm "Câu tiếp": tự sang từng câu theo sức mình. Mở lại bài đang tụng dở thì hỏi có tụng
 tiếp chỗ cũ không; thanh trên cùng cho biết đã tụng được bao nhiêu và còn khoảng bao lâu, kèm nút "Mục lục" để nhảy
 tới quyển, phẩm và chọn số phút tụng mỗi ngày. Tụng xong buổi hay hết bài thì hiện bảng hồi hướng và lịch công phu.

 Chỗ trống trong lời kinh (như "Đệ tử chúng con tên..." của Lương Hoàng Sám) đã điền thông tin người tụng; chưa có thì
 là ô vàng nhắc tự nói. Chạm vào chỗ đó (hay bấm "Bắt đầu nói" ở thẻ đầu bài) để nói cho app nhớ.

 - resume: tụng tiếp ngay chỗ dở lần trước, không hỏi lại (mở từ thẻ "Tụng tiếp" ở Trang chủ)
 */
struct ChantScreen: View {
    let chantId: String
    let resume: Bool
    let route: Route
    @EnvironmentObject private var container: AppContainer

    var body: some View {
        ChantView(container: container, chantId: chantId, resume: resume, route: route)
    }
}

private struct ChantView: View {
    let route: Route
    @StateObject private var model: ChantModel
    @EnvironmentObject private var userData: UserDataStore
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var player: PlayerController
    @EnvironmentObject private var chanting: ChantingState
    @Environment(\.scenePhase) private var scenePhase
    @State private var showContents = false
    /// Bảng nói thông tin người tụng đang mở; nil khi bảng đóng.
    @State private var fieldRequest: PrayerFieldRequest?

    init(container: AppContainer, chantId: String, resume: Bool, route: Route) {
        self.route = route
        _model = StateObject(wrappedValue: ChantModel(chantId: chantId, resume: resume, container: container))
    }

    var body: some View {
        let readAlong = model.readAlong
        let lines = model.lines
        let lastLine = (lines?.count ?? 0) - 1
        let session = model.chantSession
        let offer = model.resumeOffer
        ReadingScreen(
            title: model.chant?.title ?? "",
            lines: lines,
            textSize: model.textSize.value,
            appearance: userData.readingAppearance,
            readAlong: readAlong,
            verb: "tụng",
            pace: userData.chantPace,
            onBack: { router.back() },
            onTextSizeChange: { model.setTextSize($0) },
            onAppearanceChange: { model.setAppearance($0) },
            onTogglePace: { model.togglePacing() },
            onPaceChange: { model.setPace($0) },
            onStep: { model.stepNext() },
            onStepBack: { model.stepBack() },
            onUndoJump: { model.undoJump() },
            onSelectLine: { model.selectLine($0) },
            onVisibleLinesChange: { model.onVisibleLinesChange($0) },
            progress: model.progress,
            onOpenContents: lastLine >= 0 ? { showContents = true } : nil,
            jumpToLine: model.jumpToLine,
            onJumpHandled: { model.onJumpHandled() },
            onMarkClick: { key in
                guard let field = PrayerBlank(rawValue: key), field.editable else { return }
                fieldRequest = .forField(field, guided: false)
            },
            header: { header },
            belowLine: { index in
                // Dòng đánh dấu hết buổi tụng hôm nay (buổi tụng tới hết bài thì không cần).
                if let session, session.endLine == index, index < lastLine {
                    SessionEndMarker(session: session)
                }
            },
            aboveControls: {
                if let offer {
                    ResumeOfferCard(offer: offer, onResume: { model.resume() }, onStartOver: { model.startOver() })
                }
            }
        )
        .sheet(item: $fieldRequest) { request in
            PrayerFieldSheet(
                request: request,
                value: { userData.prayerProfile.field($0) },
                onSave: { field, value in model.setProfileField(field, value) },
                onDismiss: { fieldRequest = nil }
            )
        }
        .background(Color.clear.sheet(isPresented: $showContents) { contentsSheet })
        .background(Color.clear.sheet(isPresented: completionShown) { completionSheet })
        .onAppear {
            model.onScreenShown()
            model.resumeAfterHidden(onTop: true)
        }
        .onDisappear {
            model.onScreenHidden()
            model.pauseWhileHidden()
            chanting.active = false
        }
        .onChange(of: scenePhase) { phase in
            switch phase {
            case .background:
                model.onScreenHidden()
                model.pauseWhileHidden()
            case .active:
                model.onScreenShown()
                // Mở lại bằng thông báo thì app hiện lại trước, màn hình mới mở sau: chờ chốc lát rồi mới hỏi màn tụng
                // này còn hiện trên cùng không, để bài cũ không kịp thỉnh chuông khi đang bị che.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    let playerVisible = router.playerOpen && player.nowPlaying.hasMedia
                    model.resumeAfterHidden(onTop: router.isOnTop(route, playerVisible: playerVisible))
                }
            default:
                break
            }
        }
        // Đang tụng thì ẩn trình phát nhỏ ở đáy cho khỏi bấm nhầm.
        .onChange(of: readAlong.pacing || readAlong.stepping) { active in
            chanting.active = active
        }
    }

    @ViewBuilder
    private var header: some View {
        if let chant = model.chant {
            VStack(spacing: 0) {
                ChantHeader(
                    chant: chant,
                    source: model.content?.source,
                    textSize: model.textSize.value,
                    hasText: !(model.lines ?? []).isEmpty,
                    inferredBells: model.content?.inferredBells ?? false,
                    isFavorite: userData.favoriteChants.contains(chant.id),
                    onToggleFavorite: { model.toggleFavorite() }
                )
                if model.askName {
                    AskNameCard(
                        textSize: model.textSize.value,
                        onSpeak: { fieldRequest = .forField(.name, guided: true) },
                        onLater: { model.dismissAskName() }
                    )
                }
            }
        }
    }

    private var completionShown: Binding<Bool> {
        Binding(
            get: { model.completion != nil },
            set: { shown in if !shown { model.dismissCompletion() } }
        )
    }

    private var contentsSheet: some View {
        let pace = userData.chantPace
        return ContentsSheet(
            contents: model.content?.contents ?? [],
            contentsMinutes: model.content?.contentsMinutes(pace) ?? [],
            currentLine: model.currentLine,
            totalMinutes: model.content?.totalMinutes(pace) ?? 0,
            dailyMinutes: userData.dailyChantMinutes,
            session: model.chantSession,
            onJump: { line in
                showContents = false
                model.jumpTo(line)
            },
            onDailyMinutesChange: { model.setDailyMinutes($0) },
            onDismiss: { showContents = false }
        )
    }

    private var completionSheet: some View {
        CompletionSheet(
            completion: model.completion ?? .chant,
            chantTitle: model.chant?.title ?? "",
            practice: userData.practiceLog.practiceSummary(),
            dedication: userData.dedication,
            textSize: model.textSize.value,
            onDedicationChange: { model.setDedication($0) },
            onDismiss: { model.dismissCompletion() }
        )
    }
}

// MARK: - Đầu bài

/// - inferredBells: sách không ghi dấu chuông, chỗ thỉnh chuông do app tự đặt: ghi rõ cho người tụng biết
private struct ChantHeader: View {
    let chant: Chant
    let source: Source?
    let textSize: Double
    let hasText: Bool
    let inferredBells: Bool
    let isFavorite: Bool
    let onToggleFavorite: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(spacing: 0) {
            Text(chant.heading ?? chant.title)
                .appFont(size: CGFloat(textSize * 1.2), weight: .semibold, serif: true, lineHeight: CGFloat(textSize * 1.6))
                .foregroundColor(colors.onSurface)
                .multilineTextAlignment(.center)
            if let subtitle = chant.subtitle {
                Text(subtitle).appFont(.titleMedium).foregroundColor(colors.primary).multilineTextAlignment(.center)
                    .padding(.top, 4)
            }
            // Giấy phép và ghi chú xin phép của bản dịch nằm ở mục Nguồn nội dung; ở đây chỉ ghi nguồn.
            if let source {
                Text("Nguồn: \(source.name)").appFont(.bodySmall).foregroundColor(colors.onSurfaceVariant)
                    .multilineTextAlignment(.center)
                    .padding(.top, 4)
            }
            Button(action: onToggleFavorite) {
                IconLabel(systemImage: isFavorite ? "heart.fill" : "heart",
                          title: isFavorite ? "Đã lưu vào Của tôi" : "Lưu vào Của tôi")
            }
            .appStyle(.tonal, minHeight: 44)
            .padding(.top, 10)
            Text(hint)
                .appFont(.bodyLarge)
                .foregroundColor(colors.onSurfaceVariant)
                .multilineTextAlignment(.center)
                .padding(.top, 8)
            Rectangle().fill(colors.outlineVariant).frame(height: 1).padding(.top, 12).padding(.bottom, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 8)
    }

    private var hint: String {
        guard hasText else { return "Bài này chưa có lời để tụng theo." }
        var text = "Bấm \"Tự chạy\" để chữ tự chạy theo nhịp, hoặc \"Câu tiếp\" để tự sang từng câu."
        if inferredBells {
            text += " Sách không ghi chỗ thỉnh chuông, nên chuông sẽ tự thỉnh sau mỗi câu \"Nam mô…\", cuối mỗi phần và" +
                " ba tiếng cuối bài."
        }
        return text
    }
}

/// Thẻ hỏi họ tên, năm sinh, nơi ở ở đầu bài, để điện thoại điền sẵn vào bài khấn, bài sám.
struct AskNameCard: View {
    let textSize: Double
    let onSpeak: () -> Void
    let onLater: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Bác ơi, bác nói họ tên, năm sinh, nơi ở một lần nhé")
                .appFont(size: CGFloat(textSize * 0.95), lineHeight: CGFloat(textSize * 1.35))
            Text("Điện thoại hỏi lần lượt từng điều. Từ nay, những điều này có sẵn trong bài khấn, bác chỉ việc đọc theo.")
                .appFont(.bodyLarge)
                .padding(.top, 4)
            HStack(spacing: 12) {
                Button(action: onSpeak) {
                    IconLabel(systemImage: "mic.fill", title: "Bắt đầu nói", style: .titleMedium, iconSize: 20)
                }
                .appStyle(.filled, minHeight: 56, fullWidth: true)
                Button(action: onLater) { Text("Để sau").appFont(.titleMedium) }
                    .appStyle(.outlined, minHeight: 56, fullWidth: true)
            }
            .padding(.top, 12)
        }
        .foregroundColor(colors.onPrimaryContainer)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(colors.primaryContainer))
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
    }
}

/// Hỏi có tụng tiếp chỗ dở lần trước không: tên phần, phần đã tụng và mấy chữ đầu câu để nhận ra chỗ cũ.
private struct ResumeOfferCard: View {
    let offer: ResumeOffer
    let onResume: () -> Void
    let onStartOver: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Lần trước tụng tới \(percentLabel(offer.fraction))" + (offer.partTitle.map { " · \($0)" } ?? ""))
                .appFont(.titleMedium)
                .lineLimit(2)
            Text("“\(offer.excerpt)”")
                .appFont(.bodyLarge, italic: true)
                .lineLimit(2)
                .padding(.top, 2)
            // Hai nút to, cùng cỡ: người lớn tuổi dễ thấy cả hai lựa chọn, khó bấm nhầm.
            HStack(spacing: 10) {
                Button(action: onStartOver) {
                    Text("Tụng từ đầu").appFont(.titleMedium).frame(maxHeight: .infinity)
                }
                .appStyle(.outlined, minHeight: 52, fullWidth: true)
                Button(action: onResume) {
                    Text("Tụng tiếp").appFont(.titleMedium).frame(maxHeight: .infinity)
                }
                .appStyle(.filled, minHeight: 52, fullWidth: true)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 10)
        }
        .foregroundColor(colors.onSecondaryContainer)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(colors.secondaryContainer))
        .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
        .padding(.bottom, 10)
    }
}

/// Dòng đánh dấu hết buổi tụng hôm nay, ngay dưới câu cuối của buổi.
private struct SessionEndMarker: View {
    let session: ChantSession
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(spacing: 2) {
            Text("Hết buổi tụng hôm nay").appFont(.titleMedium, weight: .bold)
            Text("Tụng \(approxDurationLabel(session.minutes)). Mai tụng tiếp từ đây.")
                .appFont(.bodyLarge)
                .multilineTextAlignment(.center)
        }
        .foregroundColor(colors.onTertiaryContainer)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(colors.tertiaryContainer))
        .padding(.horizontal, 8)
        .padding(.vertical, 12)
    }
}

// MARK: - Mục lục

/// Các mức số phút tụng mỗi ngày; 0 là không giới hạn.
private let dailyMinuteChoices = [0, 15, 30, 45, 60]

private func dailyMinutesLabel(_ minutes: Int) -> String {
    switch minutes {
    case 0: return "Không giới hạn"
    case 60: return "1 giờ"
    default: return "\(minutes) phút"
    }
}

/**
 Mục lục của bài: chọn số phút tụng mỗi ngày (buổi tụng hôm nay dừng ở cuối phẩm gần đủ số phút đó), và các quyển,
 phẩm (hay các phần) kèm thời gian tụng ước tính theo nhịp đang chọn; mục đang tụng được tô nền. Mỗi mục có nút "Tụng"
 để mở bài ở đó.
 */
private struct ContentsSheet: View {
    let contents: [ContentsEntry]
    let contentsMinutes: [Double]
    let currentLine: Int
    let totalMinutes: Double
    let dailyMinutes: Int
    let session: ChantSession?
    let onJump: (Int) -> Void
    let onDailyMinutesChange: (Int) -> Void
    let onDismiss: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        let current = contents.lastIndex { $0.line <= currentLine } ?? -1
        VStack(spacing: 0) {
            // Tên bảng và nút "Đóng" nằm ngoài danh sách: bảng mở ở mục đang tụng vẫn thấy nút đóng.
            SheetHeader(title: "Mục lục", subtitle: "Tụng cả bài \(approxDurationLabel(totalMinutes))", onClose: onDismiss)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        dailyPicker
                        ForEach(Array(contents.enumerated()), id: \.element.line) { index, entry in
                            ContentsRow(
                                entry: entry,
                                minutes: contentsMinutes.at(index),
                                isCurrent: index == current,
                                isBefore: index < current,
                                // Mục đang tụng: đóng mục lục, tụng tiếp đúng chỗ đang dở; mục khác: mở bài ở đầu mục.
                                onTap: index == current ? onDismiss : { onJump(entry.line) }
                            )
                            .id(entry.line)
                        }
                    }
                    .padding(.bottom, 24)
                }
                .onAppear {
                    // Mở ra là thấy mục đang tụng, phía trên còn vài mục.
                    if current > 2 { proxy.scrollTo(contents[current - 2].line, anchor: .top) }
                }
            }
        }
        .appSheetBackground(colors.surfaceContainerLow)
        .presentationDetents([.large])
    }

    private var dailyPicker: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Mỗi ngày tụng").appFont(.titleMedium).foregroundColor(colors.onSurface)
            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(dailyMinuteChoices, id: \.self) { minutes in
                    ChoiceChip(label: dailyMinutesLabel(minutes), selected: minutes == dailyMinutes, minHeight: 52,
                               style: .titleMedium, showsCheck: true) {
                        onDailyMinutesChange(minutes)
                    }
                }
            }
            .padding(.top, 8)
            if let session {
                Text(sessionLabel(session))
                    .appFont(.bodyLarge)
                    .foregroundColor(colors.primary)
                    .padding(.top, 4)
            }
            Rectangle().fill(colors.outlineVariant).frame(height: 1).padding(.top, 16)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    private func sessionLabel(_ session: ChantSession) -> String {
        var text = "Hôm nay tụng \(approxDurationLabel(session.minutes))"
        if let title = session.endTitle {
            text += session.endsAtPart ? ", tới hết \(title)" : ", tới giữa \(title)"
        }
        return text + ". Tụng tới đó chữ sẽ tự dừng."
    }
}

/**
 Một mục trong mục lục, kèm nút "Tụng" to, rõ ở bên phải để người lớn tuổi biết bấm vào đâu: bấm là mở bài đúng đầu mục
 đó. Mục đang tụng có nút "Tụng tiếp": đóng mục lục, tụng tiếp đúng chỗ đang dở. Chạm vào cả hàng cũng vậy.
 */
private struct ContentsRow: View {
    let entry: ContentsEntry
    let minutes: Double?
    let isCurrent: Bool
    let isBefore: Bool
    let onTap: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                Text(entry.title)
                    .appFont(.titleMedium, weight: entry.level == .volume ? .bold : nil)
                    .foregroundColor(isBefore ? colors.onSurfaceVariant : colors.onSurface)
                    .multilineTextAlignment(.leading)
                let detail = [minutes.map { approxDurationLabel($0).capitalizedFirst() }, isCurrent ? "đang tụng" : nil]
                    .compactMap { $0 }
                    .joined(separator: " · ")
                if !detail.isEmpty {
                    Text(detail).appFont(.bodyLarge).foregroundColor(isCurrent ? colors.primary : colors.onSurfaceVariant)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onTap) {
                IconLabel(systemImage: "play.fill", title: isCurrent ? "Tụng tiếp" : "Tụng", style: .titleMedium, iconSize: 18)
            }
            .appStyle(isCurrent ? .filled : .tonal, minHeight: 52, horizontalPadding: 16)
        }
        .padding(.leading, entry.level == .chapter ? 36 : 20)
        .padding(.trailing, 12)
        .padding(.vertical, 10)
        .background(isCurrent ? colors.primaryContainer.opacity(0.6) : Color.clear)
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
    }
}
