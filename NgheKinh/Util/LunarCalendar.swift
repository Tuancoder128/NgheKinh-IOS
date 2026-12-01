import Foundation

/// Ngày âm lịch Việt Nam; [isLeapMonth] là tháng nhuận.
struct LunarDate: Equatable {
    let day: Int
    let month: Int
    let year: Int
    let isLeapMonth: Bool
}

/// Âm lịch Việt Nam tính theo giờ Hà Nội (GMT+7), nên có năm Tết lệch một ngày so với âm lịch Trung Quốc.
private let timeZone = 7.0

private let can = ["Giáp", "Ất", "Bính", "Đinh", "Mậu", "Kỷ", "Canh", "Tân", "Nhâm", "Quý"]
private let chi = ["Tý", "Sửu", "Dần", "Mão", "Thìn", "Tỵ", "Ngọ", "Mùi", "Thân", "Dậu", "Tuất", "Hợi"]

extension LunarDate {
    /// Tên năm âm lịch theo can chi, ví dụ năm 2026 là "Bính Ngọ".
    var yearName: String { "\(can[(year + 6) % 10]) \(chi[(year + 8) % 12])" }
}

extension LocalDate {
    /**
     Đổi ngày dương sang ngày âm lịch Việt Nam, theo thuật toán âm lịch của Hồ Ngọc Đức: tháng âm bắt đầu từ ngày Sóc
     (trăng mới); tháng 11 là tháng chứa ngày Đông chí; năm có 13 tháng thì tháng nhuận là tháng đầu tiên không chứa
     trung khí.
     */
    func toLunar() -> LunarDate {
        let dayNumber = julianDay(day, month, year)
        let k = Int(floor((Double(dayNumber) - 2415021.076998695) / 29.530588853))
        var monthStart = newMoonDay(k + 1)
        if monthStart > dayNumber { monthStart = newMoonDay(k) }
        var a11 = lunarMonth11(year)
        var b11 = a11
        var lunarYear: Int
        if a11 >= monthStart {
            lunarYear = year
            a11 = lunarMonth11(year - 1)
        } else {
            lunarYear = year + 1
            b11 = lunarMonth11(year + 1)
        }
        let diff = (monthStart - a11) / 29
        var lunarMonth = diff + 11
        var isLeapMonth = false
        if b11 - a11 > 365 {
            let leapMonthDiff = leapMonthOffset(a11)
            if diff >= leapMonthDiff {
                lunarMonth = diff + 10
                isLeapMonth = diff == leapMonthDiff
            }
        }
        if lunarMonth > 12 { lunarMonth -= 12 }
        if lunarMonth >= 11 && diff < 4 { lunarYear -= 1 }
        return LunarDate(day: dayNumber - monthStart + 1, month: lunarMonth, year: lunarYear, isLeapMonth: isLeapMonth)
    }
}

/// Số ngày Julius của một ngày dương (lịch Gregory, trước 15/10/1582 dùng lịch Julius).
private func julianDay(_ day: Int, _ month: Int, _ year: Int) -> Int {
    let a = (14 - month) / 12
    let y = year + 4800 - a
    let m = month + 12 * a - 3
    let jd = day + (153 * m + 2) / 5 + 365 * y + y / 4 - y / 100 + y / 400 - 32045
    return jd < 2_299_161 ? day + (153 * m + 2) / 5 + 365 * y + y / 4 - 32083 : jd
}

/// Ngày (số ngày Julius, theo giờ Việt Nam) có Sóc thứ [k] tính từ Sóc ngày 1/1/1900.
private func newMoonDay(_ k: Int) -> Int {
    let kd = Double(k)
    let t = kd / 1236.85
    let t2 = t * t
    let t3 = t2 * t
    let dr = Double.pi / 180
    var jd1 = 2415020.75933 + 29.53058868 * kd + 0.0001178 * t2 - 0.000000155 * t3
    jd1 += 0.00033 * sin((166.56 + 132.87 * t - 0.009173 * t2) * dr)
    let m = 359.2242 + 29.10535608 * kd - 0.0000333 * t2 - 0.00000347 * t3 // dị thường trung bình của Mặt Trời
    let mpr = 306.0253 + 385.81691806 * kd + 0.0107306 * t2 + 0.00001236 * t3 // dị thường trung bình của Mặt Trăng
    let f = 21.2964 + 390.67050646 * kd - 0.0016528 * t2 - 0.00000239 * t3 // đối số vĩ độ của Mặt Trăng
    var c1 = (0.1734 - 0.000393 * t) * sin(m * dr) + 0.0021 * sin(2 * dr * m)
    c1 = c1 - 0.4068 * sin(mpr * dr) + 0.0161 * sin(dr * 2 * mpr)
    c1 -= 0.0004 * sin(dr * 3 * mpr)
    c1 = c1 + 0.0104 * sin(dr * 2 * f) - 0.0051 * sin(dr * (m + mpr))
    c1 = c1 - 0.0074 * sin(dr * (m - mpr)) + 0.0004 * sin(dr * (2 * f + m))
    c1 = c1 - 0.0004 * sin(dr * (2 * f - m)) - 0.0006 * sin(dr * (2 * f + mpr))
    c1 = c1 + 0.0010 * sin(dr * (2 * f - mpr)) + 0.0005 * sin(dr * (2 * mpr + m))
    let deltaT: Double
    if t < -11 {
        deltaT = 0.001 + 0.000839 * t + 0.0002261 * t2 - 0.00000845 * t3 - 0.000000081 * t * t3
    } else {
        deltaT = -0.000278 + 0.000265 * t + 0.000262 * t2
    }
    return Int(floor(jd1 + c1 - deltaT + 0.5 + timeZone / 24))
}

/// Kinh độ Mặt Trời lúc 0 giờ (giờ Việt Nam) của ngày [dayNumber], tính theo cung 30 độ (0..11).
private func sunLongitude(_ dayNumber: Int) -> Int {
    let t = (Double(dayNumber) - 2451545.5 - timeZone / 24) / 36525
    let t2 = t * t
    let dr = Double.pi / 180
    let m = 357.52910 + 35999.05030 * t - 0.0001559 * t2 - 0.00000048 * t * t2
    let l0 = 280.46645 + 36000.76983 * t + 0.0003032 * t2
    var dl = (1.914600 - 0.004817 * t - 0.000014 * t2) * sin(dr * m)
    dl = dl + (0.019993 - 0.000101 * t) * sin(dr * 2 * m) + 0.000290 * sin(dr * 3 * m)
    var l = (l0 + dl) * dr
    l -= Double.pi * 2 * floor(l / (Double.pi * 2))
    return Int(floor(l / Double.pi * 6))
}

/// Ngày bắt đầu tháng 11 âm lịch (tháng chứa Đông chí) của năm dương [year].
private func lunarMonth11(_ year: Int) -> Int {
    let off = julianDay(31, 12, year) - 2_415_021
    let k = Int(floor(Double(off) / 29.530588853))
    let newMoon = newMoonDay(k)
    return sunLongitude(newMoon) >= 9 ? newMoonDay(k - 1) : newMoon
}

/// Vị trí tháng nhuận, tính từ tháng 11 âm lịch bắt đầu ngày [a11].
private func leapMonthOffset(_ a11: Int) -> Int {
    let k = Int(floor((Double(a11) - 2415021.076998695) / 29.530588853 + 0.5))
    var i = 1
    var arc = sunLongitude(newMoonDay(k + i))
    var last: Int
    repeat {
        last = arc
        i += 1
        arc = sunLongitude(newMoonDay(k + i))
    } while arc != last && i < 14
    return i - 1
}
