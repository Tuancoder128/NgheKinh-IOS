import SwiftUI

/**
 Tiểu sử một vị, sắp theo thứ tự dễ đọc: tóm tắt, thông tin chính, các đoạn ngắn có tiêu đề, bài giảng trong app (nếu
 có), nguồn tham khảo, rồi nút sang vị trước hoặc vị sau.
 */
struct BiographyScreen: View {
    let biographyId: String
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var catalogStore: CatalogStore
    @Environment(\.appColors) private var colors

    var body: some View {
        let catalog = catalogStore.catalog
        let found = catalog.biography(biographyId)
        VStack(spacing: 0) {
            BackHeader(title: found?.person.rank ?? "", onBack: { router.back() })
            if let found {
                content(catalog, spotlight: found.spotlight, person: found.person)
            } else if !catalogStore.isLoaded {
                ProgressView().controlSize(.large).tint(colors.primary).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    EmptyState(title: "Không tìm thấy tiểu sử này", message: "Có thể đã được đổi trong danh mục mới.")
                }
            }
        }
        .screenBackdrop()
    }

    private func content(_ catalog: Catalog, spotlight: Spotlight, person: Biography) -> some View {
        let index = spotlight.people.firstIndex(of: person) ?? 0
        let teacher = person.teacherId.flatMap { id in catalog.teachers.first { $0.id == id } }.map { catalog.teacherItem($0) }
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                BiographyHeader(order: index + 1, person: person, spotlight: spotlight)
                Text(person.summary)
                    .appFont(size: 18, lineHeight: 28)
                    .foregroundColor(colors.onSurface)
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 8)
                if !person.facts.isEmpty {
                    FactsCard(facts: person.facts)
                }
                ForEach(Array(person.sections.enumerated()), id: \.offset) { _, section in
                    SectionBlock(section: section)
                }
                if let teacher {
                    Text("Nghe pháp của Ngài")
                        .appFont(.titleLarge)
                        .foregroundColor(colors.onSurface)
                        .padding(.horizontal, 20)
                        .padding(.top, 28)
                    TeacherContent(
                        item: teacher,
                        onOpenCategory: { router.push(.category($0)) },
                        onOpenPlaylist: { router.push(.youTubePlaylist($0)) }
                    )
                }
                if !person.references.isEmpty {
                    ReferencesBlock(references: person.references)
                }
                NeighborLinks(
                    previous: spotlight.people.at(index - 1),
                    next: spotlight.people.at(index + 1),
                    // Sang vị trước/sau thay cho trang hiện tại, để nút quay lại về thẳng danh sách.
                    onOpen: { router.replaceTop(.biography($0)) }
                )
            }
            .padding(.bottom, 32)
        }
    }
}

private struct BiographyHeader: View {
    let order: Int
    let person: Biography
    let spotlight: Spotlight

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                OrdinalBadge(number: order, size: 36, container: .white.opacity(0.2), content: .white)
                Text(person.rank).appFont(.labelLarge).foregroundColor(.white.opacity(0.9))
            }
            Text(person.name).appFont(.headlineSmall).foregroundColor(.white).padding(.top, 12)
            Text(person.lifespan).appFont(.bodyMedium).foregroundColor(.white.opacity(0.85)).padding(.top, 6)
            Text("\(spotlight.tenureLabel): \(person.tenure)").appFont(.bodyMedium).foregroundColor(.white.opacity(0.85))
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            ZStack {
                gradientFill(spotlight.colors)
                LeafWatermark()
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
}

/// Bảng thông tin chính: mỗi dòng một nhãn nhỏ và nội dung, để đọc lướt nhanh.
private struct FactsCard: View {
    let facts: [BioFact]
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Thông tin chính").appFont(.titleMedium).foregroundColor(colors.onSurface)
            ForEach(Array(facts.enumerated()), id: \.offset) { index, fact in
                if index > 0 {
                    Rectangle().fill(colors.outlineVariant.opacity(0.6)).frame(height: 1)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(fact.label).appFont(.labelMedium).foregroundColor(colors.primary)
                    Text(fact.value).appFont(.bodyLarge).foregroundColor(colors.onSurface)
                }
                .padding(.vertical, 10)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(colors.surfaceContainerLow))
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
}

private struct SectionBlock: View {
    let section: BioSection
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(section.title).appFont(.titleLarge).foregroundColor(colors.onSurface)
            ForEach(Array(section.text.components(separatedBy: "\n\n").enumerated()), id: \.offset) { _, paragraph in
                Text(paragraph.trimmingCharacters(in: .whitespacesAndNewlines))
                    .appFont(size: 16, lineHeight: 26)
                    .foregroundColor(colors.onSurface)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.top, 16)
    }
}

private struct ReferencesBlock: View {
    let references: [Reference]
    @Environment(\.appColors) private var colors
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Nguồn tham khảo").appFont(.titleMedium).foregroundColor(colors.onSurface)
            Text("Tiểu sử được tóm lược từ các nguồn dưới đây. Bấm để mở bài gốc.")
                .appFont(.bodySmall)
                .foregroundColor(colors.onSurfaceVariant)
                .padding(.bottom, 4)
            ForEach(Array(references.enumerated()), id: \.offset) { _, reference in
                Button {
                    if let url = URL(string: reference.url) { openURL(url) }
                } label: {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "link").font(.system(size: 15)).padding(.top, 2)
                        Text(reference.title).appFont(.bodyMedium).multilineTextAlignment(.leading)
                    }
                    .foregroundColor(colors.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 8)
    }
}

/// Nút sang vị đời trước và đời kế tiếp, để đọc nối tiếp mà không phải quay lại danh sách.
private struct NeighborLinks: View {
    let previous: Biography?
    let next: Biography?
    let onOpen: (String) -> Void

    var body: some View {
        if previous != nil || next != nil {
            HStack(alignment: .top, spacing: 12) {
                if let previous {
                    NeighborCard(label: "Đời trước", person: previous, alignEnd: false) { onOpen(previous.id) }
                } else {
                    Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                }
                if let next {
                    NeighborCard(label: "Đời kế tiếp", person: next, alignEnd: true) { onOpen(next.id) }
                } else {
                    Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                }
            }
            .padding(16)
        }
    }
}

private struct NeighborCard: View {
    let label: String
    let person: Biography
    let alignEnd: Bool
    let onTap: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        let alignment: HorizontalAlignment = alignEnd ? .trailing : .leading
        let textAlignment: TextAlignment = alignEnd ? .trailing : .leading
        Button(action: onTap) {
            VStack(alignment: alignment, spacing: 4) {
                HStack(spacing: 4) {
                    if !alignEnd { Image(systemName: "arrow.left").font(.system(size: 13, weight: .semibold)) }
                    Text(label).appFont(.labelMedium)
                    if alignEnd { Image(systemName: "arrow.right").font(.system(size: 13, weight: .semibold)) }
                }
                .foregroundColor(colors.primary)
                Text(person.rank).appFont(.titleSmall).foregroundColor(colors.onSurface).multilineTextAlignment(textAlignment)
                Text(person.name).appFont(.bodySmall).foregroundColor(colors.onSurfaceVariant)
                    .multilineTextAlignment(textAlignment)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: alignEnd ? .trailing : .leading)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(colors.surfaceContainerLow))
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(PressableStyle())
    }
}
