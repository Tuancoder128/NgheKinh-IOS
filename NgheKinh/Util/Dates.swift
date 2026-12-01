import Foundation

private let weekdays = ["Thứ Hai", "Thứ Ba", "Thứ Tư", "Thứ Năm", "Thứ Sáu", "Thứ Bảy", "Chủ Nhật"]

/// "Thứ Tư, 28 tháng 10, 2026"
func todayLabel(_ date: LocalDate = .today()) -> String {
    "\(weekdays[date.dayOfWeek - 1]), \(date.day) tháng \(date.month), \(date.year)"
}

/// "ngày 20 tháng 9 năm Bính Ngọ"; đầu tháng là "mùng", tháng 1 là "Giêng", tháng 12 là "Chạp", có ghi tháng nhuận.
func lunarDateLabel(_ date: LocalDate = .today()) -> String {
    let lunar = date.toLunar()
    let day = lunar.day <= 10 ? "mùng \(lunar.day)" : "\(lunar.day)"
    return "ngày \(day) tháng \(lunar.monthLabel) năm \(lunar.yearName)"
}

/// "Mùng 1 tháng 10 · Bính Ngọ", "Ngày 20 tháng Chạp · Bính Ngọ": ngày âm lịch ngắn gọn cho thẻ "Hôm nay" ở Trang chủ.
func lunarShortLabel(_ date: LocalDate = .today()) -> String {
    let lunar = date.toLunar()
    let day = lunar.day <= 10 ? "Mùng \(lunar.day)" : "Ngày \(lunar.day)"
    return "\(day) tháng \(lunar.monthLabel) · \(lunar.yearName)"
}

private extension LunarDate {
    /// Tháng âm lịch: tháng 1 là "Giêng", tháng 12 là "Chạp", còn lại ghi số; có ghi tháng nhuận.
    var monthLabel: String {
        let name: String
        switch month {
        case 1: name = "Giêng"
        case 12: name = "Chạp"
        default: name = "\(month)"
        }
        return isLeapMonth ? "\(name) nhuận" : name
    }
}

/// Giờ nói như người Việt: "5 giờ sáng", "7 giờ 30 tối".
func timeLabel(_ hour: Int, _ minute: Int) -> String {
    let period: String
    switch hour {
    case 0, 22, 23: period = "đêm"
    case 1...10: period = "sáng"
    case 11, 12: period = "trưa"
    case 13...17: period = "chiều"
    default: period = "tối"
    }
    let clock = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
    return minute == 0 ? "\(clock) giờ \(period)" : "\(clock) giờ \(minute) \(period)"
}

func greeting(_ hour: Int = Calendar.current.component(.hour, from: Date())) -> String {
    switch hour {
    case 4...10: return "Chào buổi sáng"
    case 11...13: return "Chào buổi trưa"
    case 14...17: return "Chào buổi chiều"
    default: return "Chào buổi tối"
    }
}

/**
 Thời gian ước tính, nói tròn cho dễ nghe: "khoảng 7 phút", "khoảng 25 phút", "khoảng 1 giờ 40 phút", "khoảng 17 giờ".
 Dưới 10 phút tính từng phút, dưới 1 giờ tròn 5 phút, dưới 10 giờ tròn 10 phút, từ 10 giờ trở lên chỉ tính giờ.
 */
func approxDurationLabel(_ minutes: Double) -> String {
    if minutes < 1 { return "dưới 1 phút" }
    if minutes < 10 { return "khoảng \(Int(minutes.rounded())) phút" }
    if minutes < 57.5 { return "khoảng \(Int((minutes / 5).rounded()) * 5) phút" }
    if minutes >= 9.5 * 60 { return "khoảng \(Int((minutes / 60).rounded())) giờ" }
    let rounded = Int((minutes / 10).rounded()) * 10
    let hours = rounded / 60
    let rest = rounded % 60
    return rest == 0 ? "khoảng \(hours) giờ" : "khoảng \(hours) giờ \(rest) phút"
}

/// Thời gian đã tụng: "40 phút", "6 giờ 40 phút", "2 giờ"; chưa tới một phút là "dưới 1 phút".
func practiceDurationLabel(_ seconds: Int) -> String {
    let minutes = seconds / 60
    if minutes < 1 { return "dưới 1 phút" }
    let hours = minutes / 60
    let rest = minutes % 60
    if hours == 0 { return "\(rest) phút" }
    if rest == 0 { return "\(hours) giờ" }
    return "\(hours) giờ \(rest) phút"
}
