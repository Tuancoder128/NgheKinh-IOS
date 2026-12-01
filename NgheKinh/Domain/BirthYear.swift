import Foundation

/**
 Năm sinh từ lời nói (chữ máy nghe được) hay chữ gõ, như "1955", "sinh năm 1955", "55", "năm lăm", "một nghìn chín trăm
 năm mươi lăm". Năm hai chữ số là năm 19xx, trừ khi như vậy thì quá già (thì là 20xx). nil khi không ra một năm sinh
 hợp lý, từ 1900 tới [currentYear].
 */
func parseBirthYear(_ spoken: String, currentYear: Int) -> Int? {
    let years = minYear...max(currentYear, minYear)
    // Máy nghe thường viết sẵn thành số.
    let groups = digitsPattern.findAll(in: spoken).map(\.value)
    if !groups.isEmpty {
        if let fourDigits = groups.first(where: { $0.count == 4 }) {
            return Int(fourDigits).flatMap { years.contains($0) ? $0 : nil }
        }
        // "19 55" bị tách đôi.
        let joined = groups.joined()
        if joined.count == 4 { return Int(joined).flatMap { years.contains($0) ? $0 : nil } }
        return groups.last(where: { $0.count == 2 }).flatMap { Int($0) }.flatMap { twoDigitYear($0, currentYear) }
    }
    let words = notLetters.split(spoken.lowercased()).filter { !$0.isEmpty }
    guard let start = words.firstIndex(where: { numberWords.contains($0) }) else { return nil }
    let run = Array(words[start...].prefix { numberWords.contains($0) })
    // "năm" đứng đầu có khi là "năm" của "sinh năm", không phải số 5: đọc cả câu không ra năm thì bỏ chữ đó đi.
    var candidates = [run]
    if run.count > 1 && run[0] == "năm" { candidates.append(Array(run.dropFirst())) }
    for candidate in candidates {
        guard let number = vietnameseNumber(candidate) else { continue }
        if years.contains(number) { return number }
        if (10...99).contains(number), let year = twoDigitYear(number, currentYear) { return year }
    }
    return nil
}

/// "55" là 1955; "05" là 2005 vì 1905 thì quá già.
private func twoDigitYear(_ twoDigits: Int, _ currentYear: Int) -> Int? {
    let year = currentYear - (1900 + twoDigits) > maxAge ? 2000 + twoDigits : 1900 + twoDigits
    return year <= currentYear ? year : nil
}

/**
 Số đọc bằng chữ tiếng Việt: đọc từng chữ số ("năm lăm" là 55, "một chín năm lăm" là 1955) hay đọc đủ hàng ("một nghìn
 chín trăm năm mươi lăm", "hai nghìn không trăm linh năm"). nil khi không đọc ra số.
 */
private func vietnameseNumber(_ words: [String]) -> Int? {
    if !words.contains(where: { placeWords.contains($0) }) {
        if words.isEmpty || words.count > 4 || words.contains(where: { digitWords[$0] == nil }) { return nil }
        return Int(words.map { "\(digitWords[$0] ?? 0)" }.joined())
    }
    var thousands = 0
    var hundreds = 0
    var tens = 0
    var tensRead = false
    var afterHundreds = false
    // Chữ số vừa đọc, chưa biết thuộc hàng nào: tới "nghìn", "trăm", "mươi" thì biết; hết câu thì là hàng đơn vị.
    var pending: Int?
    for word in words {
        switch word {
        case "nghìn", "ngàn":
            guard let value = pending else { return nil }
            thousands = value
            pending = nil
        case "trăm":
            guard let value = pending else { return nil }
            hundreds = value
            pending = nil
            afterHundreds = true
        case "mươi":
            guard let value = pending else { return nil }
            tens = value
            pending = nil
            tensRead = true
        case "mười", "linh", "lẻ":
            if pending != nil || tensRead { return nil }
            tens = word == "mười" ? 1 : 0
            tensRead = true
        default:
            guard let digit = digitWords[word] else { return nil }
            if let value = pending {
                // "…chín trăm năm lăm": hai chữ số liền nhau sau "trăm" là hàng chục và hàng đơn vị.
                if !afterHundreds || tensRead { return nil }
                tens = value
                tensRead = true
            }
            pending = digit
        }
    }
    return thousands * 1000 + hundreds * 100 + tens * 10 + (pending ?? 0)
}

private let digitWords: [String: Int] = [
    "không": 0, "một": 1, "mốt": 1, "hai": 2, "ba": 3, "bốn": 4, "tư": 4, "năm": 5, "lăm": 5, "nhăm": 5,
    "sáu": 6, "bảy": 7, "bẩy": 7, "tám": 8, "chín": 9,
]
private let placeWords: Set<String> = ["nghìn", "ngàn", "trăm", "mươi", "mười", "linh", "lẻ"]
private let numberWords: Set<String> = Set(digitWords.keys).union(placeWords)
private let digitsPattern = Pattern(#"\d+"#)
private let notLetters = Pattern(#"[^\p{L}]+"#)
private let minYear = 1900
private let maxAge = 110
