import SwiftUI

/// Bài kệ hồi hướng quen tụng cuối mỗi buổi tụng kinh.
private let dedicationVerse = [
    "Nguyện đem công đức này",
    "Hướng về khắp tất cả",
    "Đệ tử và chúng sanh",
    "Đều trọn thành Phật đạo.",
].joined(separator: "\n")

/// Người hay được hồi hướng: chạm là thêm vào (hay bỏ khỏi) ô "Hồi hướng cho".
private let dedicationSuggestions = [
    "Ông bà, cha mẹ",
    "Người thân đã khuất",
    "Người đang đau bệnh",
    "Tất cả chúng sinh",
]

private let maxDedicationLength = 200

/**
 Bảng hiện khi tụng xong (hết buổi hôm nay hay hết bài): bài kệ hồi hướng, ô ghi người được hồi hướng (lưu lại cho lần
 sau), và lịch công phu tháng này. Người tụng đọc bài hồi hướng rồi bấm "Xong".

 - textSize: cỡ chữ đọc người dùng chọn, để bài hồi hướng to như lời kinh
 */
struct CompletionSheet: View {
    let completion: ChantCompletion
    let chantTitle: String
    let practice: PracticeSummary?
    let dedication: String
    let textSize: Double
    let onDedicationChange: (String) -> Void
    let onDismiss: () -> Void

    @State private var names: String
    @Environment(\.appColors) private var colors

    init(completion: ChantCompletion, chantTitle: String, practice: PracticeSummary?, dedication: String,
         textSize: Double, onDedicationChange: @escaping (String) -> Void, onDismiss: @escaping () -> Void) {
        self.completion = completion
        self.chantTitle = chantTitle
        self.practice = practice
        self.dedication = dedication
        self.textSize = textSize
        self.onDedicationChange = onDedicationChange
        self.onDismiss = onDismiss
        _names = State(initialValue: dedication)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(completion == .session ? "Xong buổi tụng hôm nay" : "Tụng xong \(chantTitle)")
                    .appFont(.headlineSmall)
                    .foregroundColor(colors.onSurface)
                if completion == .session {
                    Text("Mai mở bài này, bấm \"Tụng tiếp\" là tụng từ chỗ này.")
                        .appFont(.bodyLarge)
                        .foregroundColor(colors.onSurfaceVariant)
                }
                DedicationCard(names: $names, textSize: textSize).padding(.top, 16)
                if let practice {
                    PracticeCalendar(summary: practice).padding(.top, 20)
                }
                Button(action: onDismiss) { Text("Xong").appFont(.titleMedium) }
                    .appStyle(.filled, minHeight: 52, fullWidth: true)
                    .padding(.top, 20)
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 24)
        }
        .appSheetBackground(colors.surfaceContainerLow)
        .presentationDetents([.large])
        // Lưu tên người được hồi hướng khi đóng bảng (bấm "Xong" hay vuốt xuống).
        .onDisappear {
            let trimmed = names.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed != dedication { onDedicationChange(trimmed) }
        }
    }
}

/// Bài kệ hồi hướng chữ to, kèm ô ghi người được hồi hướng và vài gợi ý chạm là thêm.
private struct DedicationCard: View {
    @Binding var names: String
    let textSize: Double
    @Environment(\.appColors) private var colors
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: "bell").font(.system(size: 30)).foregroundColor(colors.tertiary)
            Text("Hồi hướng").appFont(.titleLarge, weight: .bold)
            Text(dedicationVerse)
                .appFont(size: CGFloat(textSize), lineHeight: CGFloat(textSize * 1.5))
                .multilineTextAlignment(.center)
                .padding(.top, 8)
            VStack(alignment: .leading, spacing: 4) {
                Text("Hồi hướng cho").appFont(.labelLarge).foregroundColor(colors.onSecondaryContainer)
                TextField("Ví dụ: ông bà, cha mẹ", text: Binding(
                    get: { names },
                    set: { names = String($0.prefix(maxDedicationLength)) }
                ), axis: .vertical)
                .lineLimit(1...3)
                .appFont(.bodyLarge)
                .focused($focused)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(colors.surface))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(focused ? colors.primary : colors.outline, lineWidth: focused ? 2 : 1))
                .foregroundColor(colors.onSurface)
            }
            .padding(.top, 12)
            FlowLayout(spacing: 8, lineSpacing: 8) {
                let chosen = dedicatees(names)
                ForEach(dedicationSuggestions, id: \.self) { suggestion in
                    ChoiceChip(
                        label: suggestion,
                        selected: chosen.contains { $0.caseInsensitiveCompare(suggestion) == .orderedSame },
                        minHeight: 44,
                        style: .titleSmall,
                        showsCheck: true
                    ) {
                        names = toggled(names, suggestion)
                    }
                }
            }
            .padding(.top, 8)
        }
        .foregroundColor(colors.onSecondaryContainer)
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(colors.secondaryContainer))
    }
}

/// Người được hồi hướng, ghi cách nhau bằng dấu phẩy… trừ khi một gợi ý có sẵn dấu phẩy, như "Ông bà, cha mẹ".
private func dedicatees(_ text: String) -> [String] {
    var rest = text
    var found: [String] = []
    for suggestion in dedicationSuggestions {
        if let range = rest.range(of: suggestion, options: .caseInsensitive) {
            rest.removeSubrange(range)
            found.append(suggestion)
        }
    }
    let others = rest.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    return found + others
}

/// Thêm [name] vào danh sách người được hồi hướng, hay bỏ ra nếu đã có.
private func toggled(_ text: String, _ name: String) -> String {
    let current = dedicatees(text)
    let has = current.contains { $0.caseInsensitiveCompare(name) == .orderedSame }
    let updated = has ? current.filter { $0.caseInsensitiveCompare(name) != .orderedSame } : current + [name]
    return updated.joined(separator: ", ")
}
