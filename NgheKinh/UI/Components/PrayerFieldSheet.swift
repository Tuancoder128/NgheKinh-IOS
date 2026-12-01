import SwiftUI

/// Các điều về người khấn, hỏi lần lượt theo thứ tự này: họ tên, năm sinh, nơi ở.
let personFields: [PrayerBlank] = [.name, .birthYear, .address]

/// Các điều không bắt buộc về người tụng, chỉ đọc trong bài sám: pháp danh, pháp hiệu thầy chủ lễ.
let optionalPersonFields: [PrayerBlank] = [.dharmaName, .master]

/// Bảng đang mở để nói (hay gõ) thông tin người khấn: các điều cần hỏi, điều hỏi trước tiên, có hỏi lần lượt không.
struct PrayerFieldRequest: Identifiable, Equatable {
    let fields: [PrayerBlank]
    let start: PrayerBlank
    let guided: Bool

    var id: String { start.rawValue + (guided ? "-guided" : "") }

    /// Họ tên, năm sinh, nơi ở cùng một bảng, có hàng ô các bước; điều khác một mình.
    static func forField(_ field: PrayerBlank, guided: Bool) -> PrayerFieldRequest {
        PrayerFieldRequest(fields: personFields.contains(field) ? personFields : [field], start: field, guided: guided)
    }
}

/**
 Bảng nói (hay gõ) thông tin người khấn, làm cho người cao tuổi: mỗi lần chỉ hỏi một điều, ghi rõ "Bước 1 trên 3" và câu
 hỏi to "Bác nói **họ và tên** của bác", có ví dụ và chỗ điều đó sẽ đọc trong bài khấn. Bấm nút micro thật to rồi nói;
 nói xong thì hiện chữ điện thoại nghe được để xem lại, đúng thì lưu và sang điều kế.
 */
struct PrayerFieldSheet: View {
    let request: PrayerFieldRequest
    let value: (PrayerBlank) -> String
    let onSave: (PrayerBlank, String) -> Void
    let onDismiss: () -> Void

    @StateObject private var listener = SpeechListener()
    @State private var current: PrayerBlank
    /// Chữ đang xem lại trước khi lưu (điện thoại vừa nghe được, hay đang gõ); nil khi chưa nói, chưa gõ.
    @State private var pending: String?
    /// Chữ điện thoại nghe được ở điều đang hỏi; nil khi đang gõ chữ.
    @State private var heard: String?
    @State private var error: String?
    /// Điện thoại không nghe được giọng nói: chỉ gõ chữ được.
    @State private var noVoice = false
    @FocusState private var focused: Bool
    @Environment(\.appColors) private var colors

    private let currentYear = LocalDate.today().year

    init(request: PrayerFieldRequest, value: @escaping (PrayerBlank) -> String,
         onSave: @escaping (PrayerBlank, String) -> Void, onDismiss: @escaping () -> Void) {
        self.request = request
        self.value = value
        self.onSave = onSave
        self.onDismiss = onDismiss
        _current = State(initialValue: request.start)
    }

    private var index: Int { request.fields.firstIndex(of: current) ?? 0 }
    private var next: PrayerBlank? { request.guided ? request.fields.at(index + 1) : nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if request.fields.count > 1 {
                    Text("Thông tin người khấn").appFont(.headlineSmall).foregroundColor(colors.onSurface)
                    Text("Điện thoại hỏi lần lượt từng điều. Bác bấm micro rồi nói đúng điều đang hỏi.")
                        .appFont(.bodyLarge).foregroundColor(colors.onSurfaceVariant)
                    stepRow.padding(.top, 12)
                    Text("Bước \(index + 1) trên \(request.fields.count)")
                        .appFont(.titleMedium).foregroundColor(colors.primary).padding(.top, 16)
                }
                question
                Text(current.example).appFont(.bodyLarge).foregroundColor(colors.onSurfaceVariant).padding(.top, 4)
                Text(current.note).appFont(.bodyMedium).foregroundColor(colors.onSurfaceVariant)
                if noVoice {
                    Text(noVoiceMessage).appFont(.bodyLarge).foregroundColor(colors.error).padding(.top, 8)
                }
                Spacer().frame(height: 16)
                if listener.isListening {
                    ListeningPanel(listener: listener, prompt: current.voicePrompt)
                } else if let text = pending {
                    editor(text)
                } else {
                    actions
                }
                SheetCloseButton(action: close, fullWidth: true).padding(.top, 8)
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 24)
        }
        .appSheetBackground(colors.surfaceContainerLow)
        .presentationDetents([.large])
        .onChange(of: listener.errorMessage) { message in
            guard let message else { return }
            if message == noVoiceMessage {
                noVoice = true
                heard = nil
                pending = pending ?? value(current)
            } else {
                error = message
            }
        }
    }

    // MARK: - Các phần của bảng

    /// Hàng ô các điều cần nói: điều đang hỏi tô màu, viền đậm; điều đã có thì có dấu ✓. Chạm vào một ô để nói điều đó.
    private var stepRow: some View {
        HStack(spacing: 8) {
            ForEach(Array(request.fields.enumerated()), id: \.element) { position, field in
                let isCurrent = field == current
                Button { goTo(field) } label: {
                    VStack(spacing: 2) {
                        HStack(spacing: 4) {
                            Text("\(position + 1)").appFont(.titleMedium, weight: .bold)
                            if !value(field).isEmpty {
                                Image(systemName: "checkmark.circle.fill").font(.system(size: 16)).foregroundColor(colors.primary)
                                    .accessibilityLabel("đã có")
                            }
                        }
                        Text(field.title).appFont(.labelLarge, weight: isCurrent ? .bold : nil).multilineTextAlignment(.center)
                    }
                    .foregroundColor(isCurrent ? colors.onPrimaryContainer : colors.onSurfaceVariant)
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .padding(.horizontal, 6)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(isCurrent ? colors.primaryContainer : colors.surfaceContainerHigh))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(isCurrent ? colors.primary : colors.outlineVariant, lineWidth: isCurrent ? 2 : 1))
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// Câu hỏi to: "Bác nói họ và tên của bác", điều đang hỏi chữ đậm, màu nhấn.
    private var question: some View {
        let parts = current.question
        return (Text(parts.0) + Text(parts.1).bold().foregroundColor(colors.primary) + Text(parts.2))
            .appFont(.headlineSmall)
            .foregroundColor(colors.onSurface)
    }

    /// Các nút khi chưa nói: điều đã lưu (nếu có), nút micro thật to, "Gõ chữ", "Bỏ qua" và xoá điều đã lưu.
    private var actions: some View {
        let saved = value(current)
        let skipLabel: String? = !request.guided ? nil : (next != nil ? "Bỏ qua" : "Xong")
        return VStack(alignment: .leading, spacing: 12) {
            if !saved.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Đã lưu:").appFont(.bodyLarge).foregroundColor(colors.onSurfaceVariant)
                    Text(saved).appFont(.titleLarge, weight: .bold).foregroundColor(colors.onSurface)
                }
                .padding(.bottom, 4)
            }
            if let error {
                Text(error).appFont(.bodyLarge).foregroundColor(colors.error)
            }
            // Nút micro thật to, cả bề ngang: người cao tuổi nói dễ hơn gõ chữ.
            if !noVoice {
                Button(action: startListening) {
                    IconLabel(systemImage: "mic.fill", title: "Bấm rồi nói \(current.spokenName)", style: .titleLarge,
                              iconSize: 28)
                }
                .appStyle(.filled, minHeight: 76, fullWidth: true)
            }
            HStack(spacing: 12) {
                Button {
                    pending = value(current)
                    heard = nil
                    error = nil
                    focused = true
                } label: {
                    IconLabel(systemImage: "keyboard", title: "Gõ chữ", style: .titleMedium, iconSize: 20)
                }
                .appStyle(.outlined, minHeight: 56, fullWidth: true)
                if let skipLabel {
                    Button(action: finishStep) { Text(skipLabel).appFont(.titleMedium) }
                        .appStyle(.outlined, minHeight: 56, fullWidth: true)
                }
            }
            if !saved.isEmpty {
                Button {
                    onSave(current, "")
                    if !request.guided { onDismiss() }
                } label: {
                    Text("Xoá \(current.spokenName) đã lưu").appFont(.titleMedium).foregroundColor(colors.error)
                }
                .appStyle(.text, minHeight: 52, fullWidth: true)
            }
        }
    }

    /// Ô chữ để gõ, hay xem lại chữ điện thoại vừa nghe được, kèm nút lưu to và nút nói lại.
    private func editor(_ text: String) -> some View {
        let heardOk = heard != nil && error == nil
        let nextStep = next.map { _ in index + 2 }
        return VStack(alignment: .leading, spacing: 12) {
            if let heard {
                Text(error != nil ? "Điện thoại nghe được: \"\(heard)\"" : "Điện thoại nghe được \(current.spokenName):")
                    .appFont(.bodyLarge)
                    .foregroundColor(colors.onSurface)
            }
            TextField(current.example, text: Binding(
                get: { pending ?? "" },
                set: { changed in
                    pending = current == .birthYear
                        ? String(changed.filter(\.isNumber).prefix(4))
                        : String(changed.prefix(maxFieldLength))
                    error = nil
                }
            ), axis: .vertical)
            .lineLimit(1...3)
            .appFont(.titleLarge, serif: false)
            .keyboardType(current == .birthYear ? .numberPad : .default)
            .textInputAutocapitalization(current == .address ? .sentences : .words)
            .focused($focused)
            .submitLabel(.done)
            .onSubmit(confirm)
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(colors.surface))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(focused ? colors.primary : colors.outline, lineWidth: focused ? 2 : 1))
            .foregroundColor(colors.onSurface)
            .accessibilityLabel(current.title)
            if let error {
                Text(error).appFont(.bodyLarge).foregroundColor(colors.error)
            }
            Button(action: confirm) {
                Text(confirmLabel(heard: heardOk, nextStep: nextStep)).appFont(.titleLarge, serif: false)
            }
            .appStyle(.filled, minHeight: 60, fullWidth: true)
            .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
            if !noVoice {
                Button(action: startListening) {
                    IconLabel(systemImage: "mic.fill", title: heard != nil ? "Nói lại" : "Nói thay vì gõ",
                              style: .titleMedium, iconSize: 20)
                }
                .appStyle(.outlined, minHeight: 56, fullWidth: true)
            }
        }
    }

    // MARK: - Việc của bảng

    private func goTo(_ field: PrayerBlank) {
        listener.cancel()
        current = field
        pending = nil
        heard = nil
        error = nil
        focused = false
    }

    /// Xong điều đang hỏi: sang điều kế, hay đóng bảng khi đã hết.
    private func finishStep() {
        if let next { goTo(next) } else { close() }
    }

    private func close() {
        listener.cancel()
        onDismiss()
    }

    private func startListening() {
        focused = false
        error = nil
        let field = current
        listener.start { spoken in
            guard field == current else { return }
            heard = spoken.trimmingCharacters(in: .whitespacesAndNewlines)
            if field == .birthYear {
                let year = parseBirthYear(spoken, currentYear: currentYear)
                pending = year.map(String.init) ?? ""
                error = year == nil ? birthYearNotHeard : nil
            } else {
                pending = tidy(spoken, field)
                error = nil
            }
        }
    }

    private func confirm() {
        let text = (pending ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if current == .birthYear {
            guard let year = parseBirthYear(text, currentYear: currentYear) else {
                error = birthYearInvalid
                return
            }
            onSave(current, String(year))
            finishStep()
        } else if !text.isEmpty {
            onSave(current, String(text.prefix(maxFieldLength)))
            finishStep()
        }
    }
}

/**
 Chữ trên nút lưu: "Đúng rồi, sang bước 2" khi xem lại chữ điện thoại nghe được, "Lưu, sang bước 2" khi gõ; điều cuối
 thì "Đúng rồi, lưu" hay "Lưu".
 */
private func confirmLabel(heard: Bool, nextStep: Int?) -> String {
    switch (heard, nextStep) {
    case (true, let step?): return "Đúng rồi, sang bước \(step)"
    case (true, nil): return "Đúng rồi, lưu"
    case (false, let step?): return "Lưu, sang bước \(step)"
    case (false, nil): return "Lưu"
    }
}

/// Chữ điện thoại nghe được cho gọn: bỏ dấu câu ở cuối, khoảng trắng thừa; họ tên, nơi đến lễ viết hoa chữ đầu mỗi từ.
private func tidy(_ spoken: String, _ field: PrayerBlank) -> String {
    var text = spoken.trimmingCharacters(in: .whitespacesAndNewlines)
    while let last = text.last, ".,!?;:".contains(last) { text.removeLast() }
    let words = text.split(whereSeparator: { $0.isWhitespace }).map(String.init)
    let joined = field == .address ? words.joined(separator: " ") : words.map { $0.capitalizedFirst() }.joined(separator: " ")
    return String(joined.capitalizedFirst().prefix(maxFieldLength))
}

private let birthYearNotHeard =
    "Chưa nghe ra năm sinh. Bác bấm \"Nói lại\" rồi nói, ví dụ \"một nghìn chín trăm năm mươi lăm\", hay gõ số."
private let birthYearInvalid = "Năm sinh là 4 chữ số, ví dụ 1955."
private let maxFieldLength = 150

extension PrayerBlank {
    /// Tên ngắn của điều cần nói, như "Họ tên", "Năm sinh".
    var title: String {
        switch self {
        case .name: return "Họ tên"
        case .birthYear: return "Năm sinh"
        case .address: return "Nơi ở"
        case .dharmaName: return "Pháp danh"
        case .master: return "Thầy chủ lễ"
        case .shrine: return "Nơi đến lễ"
        case .date: return "Ngày âm lịch"
        case .wish: return "Điều cầu nguyện"
        }
    }

    /// Điều đang hỏi, viết thường để ghép vào câu: "Bấm rồi nói họ tên".
    var spokenName: String {
        switch self {
        case .name: return "họ tên"
        case .birthYear: return "năm sinh"
        case .address: return "nơi ở"
        case .dharmaName: return "pháp danh"
        case .master: return "pháp hiệu thầy chủ lễ"
        case .shrine: return "nơi đến lễ"
        case .date: return "ngày âm lịch"
        case .wish: return "điều cầu nguyện"
        }
    }

    /// Câu hỏi chia ba đoạn: trước, điều đang hỏi (chữ đậm), sau.
    var question: (String, String, String) {
        switch self {
        case .name: return ("Bác nói ", "họ và tên", " của bác")
        case .birthYear: return ("Bác nói ", "năm sinh", " của bác")
        case .address: return ("Bác nói ", "nơi ở", " của bác")
        case .dharmaName: return ("Bác nói ", "pháp danh", " của bác")
        case .master: return ("Bác nói ", "pháp hiệu thầy chủ lễ", "")
        case .shrine: return ("Bác nói tên ", "Điện, Phủ, Đền", " bác đến lễ")
        case .date, .wish: return ("", spokenName, "")
        }
    }

    var example: String {
        switch self {
        case .name: return "Ví dụ: Nguyễn Văn An"
        case .birthYear: return "Ví dụ: 1955, hay nói \"năm lăm\""
        case .address: return "Ví dụ: thôn Đông, xã Yên Phú, Hà Nội"
        case .dharmaName: return "Ví dụ: Diệu Hiền"
        case .master: return "Ví dụ: Thích Minh Tâm"
        case .shrine: return "Ví dụ: Phủ Tây Hồ"
        case .date, .wish: return ""
        }
    }

    /// Điều này đọc ở đâu trong bài khấn, bài sám, để người tụng biết vì sao cần nói.
    var note: String {
        switch self {
        case .name: return "Đọc ở chỗ xưng tên: \"Tín chủ con là…\", \"Đệ tử chúng con tên…\"."
        case .birthYear: return "Không bắt buộc. Bài khấn đọc \"…sinh năm 1955\", bài sám đọc tuổi."
        case .address: return "Đọc ở chỗ \"Ngụ tại…\", \"hiện trú…\"."
        case .dharmaName: return "Không bắt buộc, cho ai đã quy y. Bài sám đọc \"…Pháp danh (pháp danh)…\"."
        case .master: return "Không bắt buộc, khi lễ sám có thầy chủ trì. Bài sám đọc \"…Tỳ kheo (pháp hiệu)…\"."
        case .shrine: return "Không nói thì trong bài đọc là \"Điện, Phủ này\"."
        case .date, .wish: return ""
        }
    }

    /// Lời mời nói, hiện khi đang nghe giọng nói.
    var voicePrompt: String {
        switch self {
        case .name: return "Bác nói họ và tên"
        case .birthYear: return "Bác nói năm sinh, ví dụ 1955"
        case .address: return "Bác nói nơi ở: thôn, xã, tỉnh"
        case .dharmaName: return "Bác nói pháp danh"
        case .master: return "Bác nói pháp hiệu thầy chủ lễ"
        case .shrine: return "Bác nói tên Điện, Phủ, Đền"
        case .date, .wish: return ""
        }
    }
}

extension PrayerProfile {
    /// Ghi [value] vào ô [field] của người tụng, người khấn.
    func with(_ field: PrayerBlank, _ value: String) -> PrayerProfile {
        var profile = self
        switch field {
        case .name: profile.name = value
        case .birthYear: profile.birthYear = value
        case .address: profile.address = value
        case .dharmaName: profile.dharmaName = value
        case .master: profile.master = value
        case .shrine: profile.shrine = value
        case .date, .wish: break
        }
        return profile
    }

    /// Giá trị đang ghi ở ô [field].
    func field(_ field: PrayerBlank) -> String {
        switch field {
        case .name: return name
        case .birthYear: return birthYear
        case .address: return address
        case .dharmaName: return dharmaName
        case .master: return master
        case .shrine: return shrine
        case .date, .wish: return ""
        }
    }
}
