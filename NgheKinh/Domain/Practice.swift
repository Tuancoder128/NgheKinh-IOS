import Foundation

/// Tụng, đọc ít nhất chừng này giây trong ngày mới tính là ngày có công phu (mở bài xem qua thì không tính).
let minPracticeSeconds = 60

/**
 Công phu trong tháng của [today]: những ngày có tụng, tổng thời gian, và chuỗi ngày tụng liên tiếp.

 - days: ngày trong tháng (1 tới 31) có công phu -> số giây đã tụng, đọc
 - totalSeconds: tổng thời gian tụng, đọc trong tháng, kể cả những ngày tụng chưa đủ một phút
 - streak: số ngày liên tiếp có công phu tính tới hôm nay; hôm nay chưa tụng thì tính tới hôm qua
 */
struct PracticeSummary: Equatable {
    let today: LocalDate
    let days: [Int: Int]
    let totalSeconds: Int
    let streak: Int
    let practicedToday: Bool
}

extension Dictionary where Key == LocalDate, Value == Int {
    /// Tóm tắt công phu từ nhật ký (ngày -> số giây đã tụng, đọc).
    func practiceSummary(today: LocalDate = .today()) -> PracticeSummary {
        let thisMonth = filter { $0.key.isSameMonth(today) }
        let practicedToday = (self[today] ?? 0) >= minPracticeSeconds
        var day = practicedToday ? today : today.minusDays(1)
        var streak = 0
        while (self[day] ?? 0) >= minPracticeSeconds {
            streak += 1
            day = day.minusDays(1)
        }
        var days: [Int: Int] = [:]
        for (date, seconds) in thisMonth where seconds >= minPracticeSeconds { days[date.day] = seconds }
        return PracticeSummary(
            today: today,
            days: days,
            totalSeconds: thisMonth.values.reduce(0, +),
            streak: streak,
            practicedToday: practicedToday
        )
    }
}
