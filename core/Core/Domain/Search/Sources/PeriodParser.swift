import CommonDomain

/// 사용자 기기 시간대(주는 월요일 시작, ARC-007) 기준으로 시점 낱말을 반열린 구간 `[from, to)`으로 바꾼다(#114, F22).
public enum PeriodParser {
    private static let maxWeeksAgo = 52
    private static let daysPerWeek = 7

    /// 시점 낱말이 아니면 nil.
    public static func parse(_ token: String, calendar: any DeviceCalendar) -> Period? {
        days(of: token, today: calendar.today).map { from, to in
            Period(label: token, from: calendar.start(of: from).rfc3339, to: calendar.start(of: to).rfc3339)
        }
    }

    /// 구간의 첫날과 끝난 다음 날.
    private static func days(of token: String, today: CalendarDay) -> (from: CalendarDay, to: CalendarDay)? {
        switch token {
        case "오늘": return (today, today.adding(days: 1))
        case "어제": return (today.adding(days: -1), today)
        case "이번주": return week(ago: 0, today: today)
        case "지난주": return week(ago: 1, today: today)
        case "이번달": return (today.startOfMonth(), today.startOfMonth(adding: 1))
        case "지난달": return (today.startOfMonth(adding: -1), today.startOfMonth())
        default: break
        }
        if let weeks = number(in: token, suffix: "주전", range: 1...maxWeeksAgo) {
            return week(ago: weeks, today: today)
        }
        if let month = number(in: token, suffix: "월", range: 1...12) {
            // 아직 오지 않은 달이면 지난해 그 달이다.
            let start = CalendarDay(year: month > today.month ? today.year - 1 : today.year, month: month, day: 1)
            return (start, start.startOfMonth(adding: 1))
        }
        return nil
    }

    private static func week(ago weeks: Int, today: CalendarDay) -> (from: CalendarDay, to: CalendarDay) {
        let monday = today.adding(days: -today.daysSinceMonday - weeks * daysPerWeek)
        return (monday, monday.adding(days: daysPerWeek))
    }

    /// `3주전`·`10월`의 숫자.
    private static func number(in token: String, suffix: String, range: ClosedRange<Int>) -> Int? {
        guard token.hasSuffix(suffix) else { return nil }
        let digits = token.dropLast(suffix.count)
        guard !digits.isEmpty, digits.allSatisfy({ $0.isASCII && $0.isNumber }),
              let value = Int(digits), range.contains(value) else { return nil }
        return value
    }
}
