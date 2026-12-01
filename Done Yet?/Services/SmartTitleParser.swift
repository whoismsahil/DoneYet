import Foundation

/// What a typed title says about its own schedule: "Take medicine at 9pm every day",
/// "Cancel subscription on 21st November 2026 at 12 am", "Lock door at 2 p.m.".
struct ParsedTitle: Equatable {
    /// The title with the schedule words taken out.
    var title: String
    /// Start of the day mentioned, if any.
    var day: Date?
    var hour: Int?
    var minute: Int?
    var repeatType: RepeatType?
    /// 1 = Sunday … 7 = Saturday, for custom weekly repeats.
    var weekdays: Set<Int> = []
    /// For "every N days".
    var interval: Int?
    /// The list named in the title ("... in Groceries"), matched against a list passed to `parse`.
    var groupID: UUID?
    /// The phrases that were understood, in the order they appear.
    var phrases: [String] = []

    var hasSchedule: Bool {
        day != nil || hour != nil || repeatType != nil
    }
}

/// Reads dates, times, repeats and a list name out of a reminder title. English only; first match
/// of each kind wins. The list is read first (so a list named like a weekday or month doesn't
/// confuse the rest), then repeats, then days, then times, so "every monday" isn't also read as
/// "monday" and a year like 2026 isn't read as a time.
struct SmartTitleParser {
    /// A list `parse` can match against, e.g. "milk in Groceries" → that list's id.
    struct ListOption {
        let id: UUID
        let name: String
    }

    let calendar: Calendar
    let now: Date

    init(calendar: Calendar = .current, now: Date = .now) {
        self.calendar = calendar
        self.now = now
    }

    func parse(_ text: String, lists: [ListOption] = []) -> ParsedTitle {
        var scan = Scan(text: text)
        var result = ParsedTitle(title: text)

        readList(&scan, into: &result, lists: lists)
        readRepeat(&scan, into: &result)
        readDay(&scan, into: &result)
        readTime(&scan, into: &result)

        result.title = scan.remainder
        result.phrases = scan.matches.sorted { $0.range.lowerBound < $1.range.lowerBound }.map(\.phrase)
        return result
    }

    // MARK: - List

    /// Longest names first, so "Work Trips" wins over a shorter "Work" that's also a list.
    private func readList(_ scan: inout Scan, into result: inout ParsedTitle, lists: [ListOption]) {
        for list in lists.sorted(by: { $0.name.count > $1.name.count }) where !list.name.isEmpty {
            let escaped = NSRegularExpression.escapedPattern(for: list.name)
            if scan.take(#"\b(?:in|to|under)\s+(?:the\s+)?\#(escaped)(?:\s+list)?\b"#) != nil {
                result.groupID = list.id
                return
            }
        }
    }

    // MARK: - Repeats

    private func readRepeat(_ scan: inout Scan, into result: inout ParsedTitle) {
        if let match = scan.take(#"\bevery\s+(\d{1,2})\s+days?\b"#), let n = Int(match[1]), n > 1 {
            result.repeatType = .custom
            result.interval = n
        } else if scan.take(#"\b(every\s*day|daily)\b"#) != nil {
            result.repeatType = .everyDay
        } else if scan.take(#"\b(every\s+weekdays?|on\s+weekdays)\b"#) != nil {
            result.repeatType = .custom
            result.weekdays = [2, 3, 4, 5, 6]
        } else if scan.take(#"\b(every\s+weekends?|on\s+weekends)\b"#) != nil {
            result.repeatType = .custom
            result.weekdays = [1, 7]
        } else if let match = scan.take(#"\bevery\s+(\#(Self.weekdayPattern)(?:\s*(?:,|and|&)\s*\#(Self.weekdayPattern))*)\b"#) {
            let days = Self.weekdays(in: match[1])
            if days.count == 1, let only = days.first {
                result.repeatType = .everyWeek
                result.day = next(weekday: only, allowingToday: true)
            } else {
                result.repeatType = .custom
                result.weekdays = days
            }
        } else if scan.take(#"\b(every\s+week|weekly)\b"#) != nil {
            result.repeatType = .everyWeek
        } else if scan.take(#"\b(every\s+month|monthly)\b"#) != nil {
            result.repeatType = .everyMonth
        } else if scan.take(#"\b(every\s+year|yearly|annually)\b"#) != nil {
            result.repeatType = .everyYear
        }
    }

    // MARK: - Days

    private func readDay(_ scan: inout Scan, into result: inout ParsedTitle) {
        let today = calendar.startOfDay(for: now)
        func offset(_ days: Int) -> Date? { calendar.date(byAdding: .day, value: days, to: today) }

        if scan.take(#"\bday\s+after\s+tomorrow\b"#) != nil {
            result.day = offset(2)
        } else if scan.take(#"\b(tomorrow|tmrw|tmr)\b"#) != nil {
            result.day = offset(1)
        } else if scan.take(#"\btoday\b"#) != nil {
            result.day = today
        } else if let match = scan.take(#"\bin\s+(\d{1,3})\s+(days?|weeks?|months?)\b"#), let n = Int(match[1]) {
            let unit: Calendar.Component = match[2].hasPrefix("day") ? .day : match[2].hasPrefix("week") ? .weekOfYear : .month
            result.day = calendar.date(byAdding: unit, value: n, to: today)
        } else if scan.take(#"\bnext\s+week\b"#) != nil {
            result.day = next(weekday: 2, allowingToday: false)
        } else if scan.take(#"\b(this\s+)?weekend\b"#) != nil {
            result.day = next(weekday: 7, allowingToday: true)
        } else if let match = scan.take(#"\b(?:on\s+)?(\d{1,2})(?:st|nd|rd|th)?\s+(?:of\s+)?\#(Self.monthPattern)\.?(?:,?\s+(\d{4}))?\b"#) {
            result.day = date(day: Int(match[1]), month: Self.month(in: match[2]), year: Int(match[3]))
        } else if let match = scan.take(#"\b(?:on\s+)?\#(Self.monthPattern)\.?\s+(\d{1,2})(?:st|nd|rd|th)?(?:,?\s+(\d{4}))?\b"#) {
            result.day = date(day: Int(match[2]), month: Self.month(in: match[1]), year: Int(match[3]))
        } else if let match = scan.take(#"\b(?:on\s+)?(next\s+)?(\#(Self.weekdayPattern))\b"#),
                  let weekday = Self.weekdays(in: match[2]).first {
            result.day = next(weekday: weekday, allowingToday: match[1].isEmpty)
        } else if let match = scan.take(#"\bon\s+the\s+(\d{1,2})(?:st|nd|rd|th)\b"#), let day = Int(match[1]) {
            result.day = date(day: day, month: nil, year: nil)
        } else if let match = scan.take(#"\bon\s+(\d{1,2})(?:st|nd|rd|th)\b"#), let day = Int(match[1]) {
            result.day = date(day: day, month: nil, year: nil)
        }
    }

    // MARK: - Times

    private func readTime(_ scan: inout Scan, into result: inout ParsedTitle) {
        if let match = scan.take(#"\b(?:at\s+)?(\d{1,2})(?::(\d{2}))?\s*(a\.?m\.?|p\.?m\.?)(?=\W|$)"#),
           let hour = Int(match[1]), (1...12).contains(hour) {
            let isPM = match[3].lowercased().hasPrefix("p")
            result.hour = hour % 12 + (isPM ? 12 : 0)
            result.minute = Int(match[2]) ?? 0
        } else if let match = scan.take(#"\b(?:at\s+)?([01]?\d|2[0-3]):([0-5]\d)\b"#) {
            result.hour = Int(match[1])
            result.minute = Int(match[2])
        } else if scan.take(#"\b(?:at\s+)?noon\b"#) != nil {
            result.hour = 12
            result.minute = 0
        } else if scan.take(#"\b(?:at\s+)?midnight\b"#) != nil {
            result.hour = 0
            result.minute = 0
        } else if scan.take(#"\btonight\b"#) != nil {
            result.hour = 20
            result.minute = 0
            if result.day == nil { result.day = calendar.startOfDay(for: now) }
        } else if let match = scan.take(#"\b(?:in\s+the\s+|this\s+)?(morning|afternoon|evening)\b"#) {
            result.hour = ["morning": 9, "afternoon": 15, "evening": 18][match[1].lowercased()]
            result.minute = 0
        } else if let match = scan.take(#"\bat\s+(\d{1,2})\b"#), let hour = Int(match[1]), (1...12).contains(hour) {
            // "at 5" with no am/pm: early hours mean the afternoon, as people usually do.
            result.hour = hour < 7 ? hour + 12 : hour
            result.minute = 0
        }
    }

    // MARK: - Helpers

    /// The next `weekday` (1 = Sunday) from today; today itself counts unless `allowingToday` is false.
    private func next(weekday: Int, allowingToday: Bool) -> Date? {
        let today = calendar.startOfDay(for: now)
        let current = calendar.component(.weekday, from: today)
        var days = (weekday - current + 7) % 7
        if days == 0, !allowingToday { days = 7 }
        return calendar.date(byAdding: .day, value: days, to: today)
    }

    /// A date with no year is this year's, or next year's once it has passed. With no month it's
    /// this month's day, or next month's.
    private func date(day: Int?, month: Int?, year: Int?) -> Date? {
        guard let day else { return nil }
        let today = calendar.startOfDay(for: now)
        var components = calendar.dateComponents([.year, .month], from: today)
        components.day = day
        if let month { components.month = month }
        if let year { components.year = year }
        guard let date = calendar.date(from: components),
              calendar.component(.day, from: date) == day else { return nil }
        guard year == nil, date < today else { return date }
        return calendar.date(byAdding: month == nil ? .month : .year, value: 1, to: date)
    }

    private static let weekdayPattern = #"(?:sun|mon|tues?|wed(?:nes)?|thu(?:rs?)?|fri|sat(?:ur)?)(?:day)?"#
    private static let monthPattern = #"(jan|feb|mar|apr|may|jun|jul|aug|sep|sept|oct|nov|dec)[a-z]*"#

    private static func weekdays(in text: String) -> Set<Int> {
        let prefixes = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"]
        let words = text.lowercased().split { !$0.isLetter }
        return Set(words.compactMap { word in prefixes.firstIndex { word.hasPrefix($0) }.map { $0 + 1 } })
    }

    private static func month(in text: String) -> Int? {
        let prefixes = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
        return prefixes.firstIndex { text.lowercased().hasPrefix($0) }.map { $0 + 1 }
    }
}

/// The title being read. Each understood phrase is blanked out so later rules can't match it again.
private struct Scan {
    struct Match {
        let range: Range<Int>
        let phrase: String
    }

    private let original: String
    private var working: String
    private(set) var matches: [Match] = []

    init(text: String) {
        original = text
        working = text
    }

    /// Every pattern here is a fixed string literal from one of the `read...` methods, so there
    /// are only ever a few dozen distinct patterns — compiling each once and reusing it avoids
    /// re-parsing the same regex on every keystroke while typing a title.
    private static var compiledPatterns: [String: NSRegularExpression] = [:]

    /// Finds the first match of `pattern`, blanks it out, and returns its capture groups
    /// (empty strings for groups that didn't take part).
    mutating func take(_ pattern: String) -> [String]? {
        let regex: NSRegularExpression
        if let cached = Scan.compiledPatterns[pattern] {
            regex = cached
        } else {
            guard let compiled = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
            Scan.compiledPatterns[pattern] = compiled
            regex = compiled
        }
        let ns = working as NSString
        guard let result = regex.firstMatch(in: working, range: NSRange(location: 0, length: ns.length)) else { return nil }

        let groups = (0..<result.numberOfRanges).map { index -> String in
            let range = result.range(at: index)
            return range.location == NSNotFound ? "" : ns.substring(with: range)
        }
        let range = result.range
        matches.append(Match(range: range.location..<(range.location + range.length), phrase: groups[0]))
        working = ns.replacingCharacters(in: range, with: String(repeating: " ", count: range.length))
        return groups
    }

    /// The title without the understood phrases, or connecting words left dangling.
    var remainder: String {
        var words = working.split(whereSeparator: \.isWhitespace).map(String.init)
        let dangling: Set<String> = ["at", "on", "by", "in", "every", "the", "for", "-", ","]
        while let last = words.last, dangling.contains(last.lowercased()) { words.removeLast() }
        while let first = words.first, dangling.contains(first.lowercased()) { words.removeFirst() }
        var title = words.joined(separator: " ")
        while let last = title.last, ",-–:;".contains(last) { title.removeLast() }
        return title.trimmingCharacters(in: .whitespaces)
    }
}
