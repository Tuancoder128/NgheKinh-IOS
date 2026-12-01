import SwiftUI

/// Nền nâu trầm của lịch công phu, cả ở giao diện sáng lẫn tối; bảng chỉ chứa lịch thì lấy đúng màu này làm nền.
let practicePanelColor = Color(argb: 0xFF21_160E)
/// Vàng kim của lịch công phu: ngày đã tụng, viền ngày hôm nay, các nét trang trí.
let practiceGold = Color(argb: 0xFFF2_C25A)

private let goldLight = Color(argb: 0xFFFF_E08A)
private let goldDeep = Color(argb: 0xFFE9_A73B)
private let titleColor = Color(argb: 0xFFF8_E2AE)
private let cream = Color(argb: 0xFFF5_E9D6)
private let creamMuted = Color(argb: 0xFFCD_B89B)
private let onGold = Color(argb: 0xFF3A_2208)
private let todayRingOnGold = Color(argb: 0xFFFF_F5DC)
private let cellTop = Color(argb: 0xFF4A_3527)
private let cellBottom = Color(argb: 0xFF3A_281C)
private let todayFill = Color(argb: 0xFF2B_1C12)
private let weekdayBarColor = Color(argb: 0xFF2D_1F15)
private let legendColor = Color(argb: 0xFF28_1B12)
private let summaryColor = Color(argb: 0xFF2A_1C12)
private let practicedFill = LinearGradient(colors: [goldLight, goldDeep], startPoint: .top, endPoint: .bottom)
private let cellFill = LinearGradient(colors: [cellTop, cellBottom], startPoint: .top, endPoint: .bottom)
private let weekdays = ["T2", "T3", "T4", "T5", "T6", "T7", "CN"]

/// "7 ngày liên tiếp", kèm lời nhắc khi hôm nay chưa tụng.
func streakLabel(_ summary: PracticeSummary) -> String {
    if summary.streak == 0 { return "Tụng mỗi ngày để có chuỗi ngày liên tiếp." }
    if summary.practicedToday { return "\(summary.streak) ngày liên tiếp" }
    return "\(summary.streak) ngày liên tiếp · hôm nay chưa tụng"
}

/**
 Lịch công phu của tháng trên nền nâu trầm. Mỗi ngày một ô bo tròn: ngày đã tụng nền vàng, hôm nay viền vàng sáng, ngày
 chưa tụng nền nâu. Dưới lịch là chú thích ba màu ô, rồi thẻ ghi số ngày và tổng thời gian đã tụng trong tháng, cùng
 chuỗi ngày tụng liên tiếp. Chỉ để tự nhìn lại, không so với ai.

 - onClose: có thì hiện nút "Đóng" cùng hàng với tên lịch, khi lịch nằm riêng trong bảng kéo lên
 */
struct PracticeCalendar: View {
    let summary: PracticeSummary
    var onClose: (() -> Void)?

    var body: some View {
        let first = summary.today.firstOfMonth
        // Ô trống trước ngày mùng 1, để ngày đầu tháng đứng đúng cột thứ.
        let offset = first.dayOfWeek - 1
        let length = first.lengthOfMonth
        let weeks = (offset + length + 6) / 7
        VStack(spacing: 0) {
            header
            Spacer().frame(height: 16)
            weekdayBar
            Spacer().frame(height: 6)
            ForEach(0..<weeks, id: \.self) { week in
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { weekday in
                        let day = week * 7 + weekday - offset + 1
                        Group {
                            if day >= 1 && day <= length {
                                DayCell(day: day, practiced: summary.days[day] != nil, isToday: day == summary.today.day)
                            } else {
                                Color.clear.frame(height: 40)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 3)
                        .padding(.vertical, 4)
                    }
                }
            }
            Spacer().frame(height: 14)
            legend
            Spacer().frame(height: 18)
            SummaryCard(summary: summary)
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 18)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(practicePanelColor))
        .foregroundColor(cream)
    }

    /// Đầu lịch: tên lịch ở giữa có đường hoa văn bên dưới, nút "✕ Đóng" đỏ bên phải như mọi bảng khác.
    private var header: some View {
        HStack(spacing: 8) {
            VStack(spacing: 4) {
                Text("Công phu tháng\u{00A0}\(summary.today.month)")
                    .appFont(.titleLarge)
                    .foregroundColor(titleColor)
                    .multilineTextAlignment(.center)
                    .shadow(color: practiceGold.opacity(0.45), radius: 9)
                HStack(spacing: 6) {
                    Rectangle()
                        .fill(LinearGradient(colors: [.clear, practiceGold], startPoint: .leading, endPoint: .trailing))
                        .frame(height: 1)
                    GoldenLotus().frame(width: 22, height: 22)
                    Rectangle()
                        .fill(LinearGradient(colors: [practiceGold, .clear], startPoint: .leading, endPoint: .trailing))
                        .frame(height: 1)
                }
                .padding(.horizontal, 20)
            }
            .frame(maxWidth: .infinity)
            if let onClose { SheetCloseButton(action: onClose) }
        }
    }

    /// Thanh thứ trong tuần bo tròn; Chủ nhật chữ vàng, có gạch chân.
    private var weekdayBar: some View {
        HStack(spacing: 0) {
            ForEach(Array(weekdays.enumerated()), id: \.offset) { index, day in
                let sunday = index == weekdays.count - 1
                VStack(spacing: 5) {
                    Text(day)
                        .appFont(.titleMedium, weight: sunday ? .bold : .medium)
                        .foregroundColor(sunday ? practiceGold : cream)
                    Capsule().fill(sunday ? practiceGold : .clear).frame(width: 24, height: 3)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.top, 10)
        .padding(.bottom, 4)
        .background(Capsule().fill(weekdayBarColor))
        .overlay(Capsule().strokeBorder(practiceGold.opacity(0.28), lineWidth: 1))
    }

    /// Chú thích dưới lịch, để người mới xem cũng hiểu ngay màu ô nào là gì.
    private var legend: some View {
        FlowLayout(spacing: 14, lineSpacing: 8, centered: true) {
            LegendItem(kind: .practiced)
            LegendItem(kind: .today)
            LegendItem(kind: .notPracticed)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(legendColor))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(practiceGold.opacity(0.4), lineWidth: 1))
    }
}

/// Một ngày trong lịch: đã tụng thì nền vàng, hôm nay thì viền vàng có quầng sáng, chưa tụng thì nền nâu.
private struct DayCell: View {
    let day: Int
    let practiced: Bool
    let isToday: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        Text("\(day)")
            .appFont(size: 18, weight: practiced || isToday ? .bold : .medium)
            .foregroundColor(practiced ? onGold : cream)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(
                Group {
                    if practiced {
                        shape.fill(practicedFill)
                    } else if isToday {
                        shape.fill(todayFill)
                    } else {
                        shape.fill(cellFill)
                    }
                }
            )
            .overlay(
                Group {
                    if isToday {
                        shape.strokeBorder(practiced ? todayRingOnGold : practiceGold, lineWidth: 2.5)
                    } else if !practiced {
                        shape.strokeBorder(practiceGold.opacity(0.12), lineWidth: 1)
                    }
                }
            )
            .shadow(color: practiceGold.opacity(isToday ? 0.45 : (practiced ? 0.2 : 0)), radius: isToday ? 5 : 3)
    }
}

private enum DayKind {
    case practiced, today, notPracticed

    var label: String {
        switch self {
        case .practiced: return "Đã tụng"
        case .today: return "Hôm nay"
        case .notPracticed: return "Chưa tụng"
        }
    }
}

/// Một mục chú thích: chấm tròn tô giống ô ngày, kèm chữ.
private struct LegendItem: View {
    let kind: DayKind

    var body: some View {
        HStack(spacing: 6) {
            Group {
                switch kind {
                case .practiced:
                    Circle().fill(practicedFill)
                case .today:
                    Circle().fill(todayFill).overlay(Circle().strokeBorder(practiceGold, lineWidth: 2.5))
                case .notPracticed:
                    Circle().fill(cellFill).overlay(Circle().strokeBorder(practiceGold.opacity(0.2), lineWidth: 1))
                }
            }
            .frame(width: 16, height: 16)
            Text(kind.label).appFont(.bodyLarge).foregroundColor(cream)
        }
    }
}

/**
 Thẻ tổng kết dưới lịch: biểu tượng tờ lịch có đồng hồ, số ngày và tổng thời gian đã tụng trong tháng chữ vàng to, rồi
 chuỗi ngày tụng liên tiếp. Góc thẻ có hoa sen mờ trang trí.
 */
private struct SummaryCard: View {
    let summary: PracticeSummary

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        HStack(spacing: 14) {
            ZStack(alignment: .bottomTrailing) {
                Image(systemName: "calendar").font(.system(size: 36)).foregroundColor(practiceGold)
                    .frame(width: 48, height: 48, alignment: .topLeading)
                Image(systemName: "clock")
                    .font(.system(size: 16))
                    .foregroundColor(practiceGold)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(summaryColor))
            }
            .frame(width: 48, height: 48)
            Rectangle().fill(practiceGold.opacity(0.55)).frame(width: 1, height: 56)
            VStack(alignment: .leading, spacing: 2) {
                if summary.days.isEmpty {
                    Text("Tháng này chưa có ngày nào tụng.").appFont(.bodyLarge).foregroundColor(cream)
                } else {
                    Text("Tháng này đã tụng").appFont(.bodyLarge).foregroundColor(cream)
                    // Không ngắt dòng giữa "12 ngày", "1 giờ 45 phút": chật thì chỉ xuống dòng sau dấu "·".
                    let duration = practiceDurationLabel(summary.totalSeconds).replacingOccurrences(of: " ", with: "\u{00A0}")
                    Text("\(summary.days.count)\u{00A0}ngày\u{00A0}· \(duration)")
                        .appFont(.titleLarge, weight: .bold, serif: false)
                        .foregroundColor(practiceGold)
                }
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "info.circle").font(.system(size: 15)).padding(.top, 3)
                    Text(streakLabel(summary)).appFont(.bodyLarge)
                }
                .foregroundColor(creamMuted)
                .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(
            ZStack(alignment: .bottomTrailing) {
                summaryColor
                GoldenLotus().frame(width: 80, height: 80).opacity(0.12).offset(x: 14, y: 16)
            }
        )
        .clipShape(shape)
        .overlay(shape.strokeBorder(practiceGold.opacity(0.8), lineWidth: 1.5))
    }
}
