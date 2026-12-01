import Foundation

/// Một ngày theo lịch dương (không có giờ), như java.time.LocalDate: tính bằng số ngày kể từ 1/1/1970.
struct LocalDate: Hashable, Comparable, CustomStringConvertible {
    let year: Int
    let month: Int
    let day: Int

    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// Hôm nay theo giờ của máy.
    static func today() -> LocalDate {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return LocalDate(year: parts.year ?? 1970, month: parts.month ?? 1, day: parts.day ?? 1)
    }

    var isLeapYear: Bool { (year % 4 == 0 && year % 100 != 0) || year % 400 == 0 }

    var lengthOfMonth: Int {
        switch month {
        case 2: return isLeapYear ? 29 : 28
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }

    /// Số ngày kể từ 1/1/1970 (thuật toán của java.time).
    var epochDay: Int {
        let y = year
        var total = 365 * y
        total += (y + 3) / 4 - (y + 99) / 100 + (y + 399) / 400
        total += (367 * month - 362) / 12
        total += day - 1
        if month > 2 {
            total -= 1
            if !isLeapYear { total -= 1 }
        }
        return total - 719_528
    }

    init(epochDay: Int) {
        var zeroDay = epochDay + 719_528 - 60
        var adjust = 0
        if zeroDay < 0 {
            let adjustCycles = (zeroDay + 1) / 146_097 - 1
            adjust = adjustCycles * 400
            zeroDay += -adjustCycles * 146_097
        }
        var yearEst = (400 * zeroDay + 591) / 146_097
        var doyEst = zeroDay - (365 * yearEst + yearEst / 4 - yearEst / 100 + yearEst / 400)
        if doyEst < 0 {
            yearEst -= 1
            doyEst = zeroDay - (365 * yearEst + yearEst / 4 - yearEst / 100 + yearEst / 400)
        }
        yearEst += adjust
        let marchDoy0 = doyEst
        let marchMonth0 = (marchDoy0 * 5 + 2) / 153
        let month = (marchMonth0 + 2) % 12 + 1
        let dom = marchDoy0 - (marchMonth0 * 306 + 5) / 10 + 1
        yearEst += marchMonth0 / 10
        self.init(year: yearEst, month: month, day: dom)
    }

    func plusDays(_ days: Int) -> LocalDate { LocalDate(epochDay: epochDay + days) }

    func minusDays(_ days: Int) -> LocalDate { plusDays(-days) }

    /// Thứ trong tuần: 1 là thứ Hai … 7 là Chủ nhật.
    var dayOfWeek: Int {
        let value = (epochDay + 3) % 7
        return (value < 0 ? value + 7 : value) + 1
    }

    /// Ngày đầu tháng.
    var firstOfMonth: LocalDate { LocalDate(year: year, month: month, day: 1) }

    func isSameMonth(_ other: LocalDate) -> Bool { year == other.year && month == other.month }

    /// "2026-11-06"
    var description: String { String(format: "%04d-%02d-%02d", year, month, day) }

    /// Đọc "2026-11-06"; sai định dạng thì nil.
    static func parse(_ text: String) -> LocalDate? {
        let parts = text.split(separator: "-")
        guard parts.count == 3, let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]),
              (1...12).contains(m), d >= 1 else { return nil }
        let date = LocalDate(year: y, month: m, day: d)
        return d <= date.lengthOfMonth ? date : nil
    }

    static func < (lhs: LocalDate, rhs: LocalDate) -> Bool { lhs.epochDay < rhs.epochDay }
}
