import CommonDomain
import SearchDomain

/// 보관함 목록을 받을 곳(#168).
enum ArchiveRequest: Equatable {
    /// 조건을 건 자료 목록.
    case items(conditions: [ArchiveCondition])
    case bundle(name: String)
    /// 찾아둔 검색어를 `찾기`처럼 읽은 값.
    case search(SearchQuery, period: Period?)
}

/// 보관함 거르기를 요청으로 바꾼다(ARC-007). 서버 값과 계약 값이 다른 곳은 여기서 맞춘다.
enum ArchiveQuery {
    private static let formatValues: Set = ["link", "text", "image", "file"]

    /// [period](터미널 시점 F22 낱말)는 목록 요청에 `from`·`to`로 덧붙인다(#278). 묶음·저장한 찾기에는 걸지 않는다.
    /// 모르는 값이나 날짜 낱말이면 nil.
    static func request(for filter: ArchiveFilter, period: String?, calendar: any DeviceCalendar) -> ArchiveRequest? {
        guard let base = request(for: filter, calendar: calendar) else { return nil }
        guard let period else { return base }
        guard case .items(let conditions) = base,
              let range = PeriodParser.parse(period, calendar: calendar) else { return nil }
        return .items(conditions: conditions + [.from(range.from), .to(range.to)])
    }

    /// 모르는 값이면 nil.
    static func request(for filter: ArchiveFilter, calendar: any DeviceCalendar) -> ArchiveRequest? {
        switch filter {
        case .all:
            return .items(conditions: [])
        case .auto(.format, let value):
            return formatValues.contains(value) ? .items(conditions: [.kind(value)]) : nil
        case .auto(.source, let value):
            return .items(conditions: [.source(value)])
        case .auto(.tag, let value):
            return .items(conditions: [.tag(value)])
        case .auto(.date, let value):
            return dateCondition(value, calendar: calendar).map { .items(conditions: [$0]) }
        case .bundle(let name):
            return .bundle(name: name)
        case .savedSearch(let query):
            let parsed = SeekCommand.parse(query) { PeriodParser.parse($0, calendar: calendar) }
            guard case .query(let search, let period) = parsed else { return nil }
            return .search(search, period: period)
        }
    }

    /// 서버 날짜 묶음은 각 구간 시작 0시 이상을 센다. `그 전`은 이번 달 1일 0시 미만이다. 주는 월요일에 시작한다.
    private static func dateCondition(_ value: String, calendar: any DeviceCalendar) -> ArchiveCondition? {
        let today = calendar.today
        func start(of day: CalendarDay) -> String { calendar.start(of: day).rfc3339UTC }
        return switch value {
        case "today": .from(start(of: today))
        case "week": .from(start(of: today.adding(days: -today.daysSinceMonday)))
        case "month": .from(start(of: today.startOfMonth()))
        case "earlier": .to(start(of: today.startOfMonth()))
        default: nil
        }
    }
}
