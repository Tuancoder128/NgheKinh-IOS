import Foundation

/**
 Ngày đặc biệt theo âm lịch để nhắc tụng kinh.

 - title: dòng đầu của thông báo, như "Hôm nay rằm tháng Bảy âm lịch – Lễ Vu Lan"
 - chantId: bài tụng hợp ngày (mã trong danh mục); nil thì nhắc bài đang tụng dở
 - reason: vì sao nên tụng hôm nay, ghi sau tên bài ở Trang chủ, như "cầu an đầu tháng"
 */
struct SpecialDay: Equatable {
    let title: String
    var chantId: String?
    let reason: String

    /// Bài gợi ý tụng hôm nay ở Trang chủ: bài hợp ngày, hay Kinh Dược Sư cầu an vào các ngày rằm, mùng 1 khác.
    var suggestedChantId: String { chantId ?? kinhDuocSu }
}

private let kinhDiaTang = "kinh-dia-tang"
private let kinhDuocSu = "kinh-duoc-su"
private let kinhADiDa = "kinh-a-di-da"

/// Tên tháng âm lịch: tháng Giêng, tháng Hai… tháng Chạp.
private let lunarMonths = ["Giêng", "Hai", "Ba", "Tư", "Năm", "Sáu", "Bảy", "Tám", "Chín", "Mười", "Mười Một", "Chạp"]

/// Các ngày rằm có tên riêng.
private let fullMoonFeasts = [1: "Tết Thượng Nguyên", 4: "Lễ Phật Đản", 7: "Lễ Vu Lan", 10: "Tết Hạ Nguyên"]

/**
 Ngày vía, ngày rằm, mùng 1 theo âm lịch Việt Nam; nil với ngày thường.
 - Vía Đức Bồ Tát Địa Tạng ngày 30 tháng Bảy, vía Đức Phật Dược Sư ngày 30 tháng Chín (tháng thiếu thì là ngày cuối
   tháng), vía Đức Phật A Di Đà ngày 17 tháng Mười Một: kèm bài kinh hợp ngày. Tháng nhuận không tính vía.
 - Rằm tháng Bảy (Lễ Vu Lan) gợi ý tụng Kinh Địa Tạng; các ngày rằm, mùng 1 khác nhắc bài đang tụng dở.
 */
func specialDayOf(_ date: LocalDate) -> SpecialDay? {
    let lunar = date.toLunar()
    let month = "tháng \(lunarMonths[lunar.month - 1])" + (lunar.isLeapMonth ? " nhuận" : "")
    let regularMonth = !lunar.isLeapMonth
    let lastDayOfMonth = date.plusDays(1).toLunar().day == 1
    if regularMonth && lunar.month == 7 && lastDayOfMonth {
        return SpecialDay(title: "Hôm nay vía Đức Bồ Tát Địa Tạng (\(lunar.day) \(month) âm lịch)",
                          chantId: kinhDiaTang, reason: "ngày vía Đức Bồ Tát Địa Tạng")
    }
    if regularMonth && lunar.month == 9 && lastDayOfMonth {
        return SpecialDay(title: "Hôm nay vía Đức Phật Dược Sư (\(lunar.day) \(month) âm lịch)",
                          chantId: kinhDuocSu, reason: "ngày vía Đức Phật Dược Sư")
    }
    if regularMonth && lunar.month == 11 && lunar.day == 17 {
        return SpecialDay(title: "Hôm nay vía Đức Phật A Di Đà (17 \(month) âm lịch)",
                          chantId: kinhADiDa, reason: "ngày vía Đức Phật A Di Đà")
    }
    if lunar.day == 15 {
        let feast = regularMonth ? fullMoonFeasts[lunar.month] : nil
        let vuLan = regularMonth && lunar.month == 7
        return SpecialDay(
            title: "Hôm nay rằm \(month) âm lịch" + (feast.map { " – \($0)" } ?? ""),
            chantId: vuLan ? kinhDiaTang : nil,
            reason: vuLan ? "Lễ Vu Lan, báo hiếu cha mẹ" : "cầu an ngày rằm"
        )
    }
    if lunar.day == 1 {
        let tet = regularMonth && lunar.month == 1
        return SpecialDay(
            title: tet ? "Hôm nay mùng 1 Tết" : "Hôm nay mùng 1 \(month) âm lịch",
            chantId: nil,
            reason: tet ? "cầu an đầu năm" : "cầu an đầu tháng"
        )
    }
    return nil
}

/// Ngày rằm hay mùng 1 sắp tới: "Mai là rằm tháng Mười", "Còn 3 ngày nữa là mùng 1 tháng Mười Một".
func nextMoonDayLabel(_ date: LocalDate) -> String {
    var ahead = 1
    while true {
        let lunar = date.plusDays(ahead).toLunar()
        if lunar.day == 1 || lunar.day == 15 {
            let day = lunar.day == 15 ? "rằm" : "mùng 1"
            let name = "\(day) tháng \(lunarMonths[lunar.month - 1])" + (lunar.isLeapMonth ? " nhuận" : "")
            return ahead == 1 ? "Mai là \(name)" : "Còn \(ahead) ngày nữa là \(name)"
        }
        ahead += 1
    }
}
