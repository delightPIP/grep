/// 어느 시간대에서 본 한 순간. RFC 3339 글로 읽고 쓴다. 1초 밑은 다루지 않는다.
public struct ZonedInstant: Equatable, Sendable {
    private static let secondsPerMinute = 60
    private static let secondsPerHour = 3600
    private static let secondsPerDay: Int64 = 86_400

    /// 1970-01-01T00:00:00Z부터 지난 초. 웹(wasm32)의 `Int`는 32비트라 2038년을 넘기면 넘친다.
    public let epochSeconds: Int64
    /// 그 순간 그 시간대가 UTC보다 앞선 초.
    public let utcOffsetSeconds: Int

    public init(epochSeconds: Int64, utcOffsetSeconds: Int) {
        self.epochSeconds = epochSeconds
        self.utcOffsetSeconds = utcOffsetSeconds
    }

    /// 그 시간대에서 [day] 0시부터 [secondsOfDay]초 지난 때.
    public init(day: CalendarDay, secondsOfDay: Int = 0, utcOffsetSeconds: Int) {
        self.init(
            epochSeconds: Int64(day.daysSinceEpoch) * Self.secondsPerDay + Int64(secondsOfDay - utcOffsetSeconds),
            utcOffsetSeconds: utcOffsetSeconds
        )
    }

    /// `2026-11-28T00:00:00+09:00`이나 `…Z` 꼴. 다른 꼴이거나 없는 날짜·시각이면 nil이다.
    public init?(rfc3339 text: String) {
        var scanner = RFC3339Scanner(text)
        guard let year = scanner.number(digits: 4), scanner.skip("-"),
              let month = scanner.number(digits: 2), scanner.skip("-"),
              let day = scanner.number(digits: 2), scanner.skip("T"),
              let time = scanner.time(), scanner.skip(":"),
              let second = scanner.number(digits: 2), second < Self.secondsPerMinute,
              scanner.skipFraction(), let offset = scanner.utcOffset(), scanner.isAtEnd else { return nil }
        let date = CalendarDay(year: year, month: month, day: day)
        // 없는 날짜(2월 30일)는 날수로 바꿨다 되돌리면 달라진다.
        guard (1...12).contains(month), CalendarDay(daysSinceEpoch: date.daysSinceEpoch) == date else { return nil }
        self.init(day: date, secondsOfDay: time + second, utcOffsetSeconds: offset)
    }

    /// 같은 순간을 다른 시간대에서 본 것.
    public func at(utcOffsetSeconds: Int) -> ZonedInstant {
        ZonedInstant(epochSeconds: epochSeconds, utcOffsetSeconds: utcOffsetSeconds)
    }

    /// 그 시간대의 날짜.
    public var day: CalendarDay {
        CalendarDay(daysSinceEpoch: Int(localSeconds.flooredQuotient(by: Self.secondsPerDay)))
    }

    /// 그 시간대의 시(0~23).
    public var hour: Int { secondsOfDay / Self.secondsPerHour }

    /// 그 시간대의 분(0~59).
    public var minute: Int { secondsOfDay % Self.secondsPerHour / Self.secondsPerMinute }

    /// `2026-11-28T00:00:00+09:00`
    public var rfc3339: String {
        let offset = abs(utcOffsetSeconds)
        let sign = utcOffsetSeconds >= 0 ? "+" : "-"
        return localText + sign + Self.pad(offset / Self.secondsPerHour) + ":"
            + Self.pad(offset % Self.secondsPerHour / Self.secondsPerMinute)
    }

    /// `2026-11-27T15:00:00Z`
    public var rfc3339UTC: String { at(utcOffsetSeconds: 0).localText + "Z" }

    private var localSeconds: Int64 { epochSeconds + Int64(utcOffsetSeconds) }

    private var secondsOfDay: Int {
        Int(localSeconds - localSeconds.flooredQuotient(by: Self.secondsPerDay) * Self.secondsPerDay)
    }

    private var localText: String {
        let date = [Self.pad(day.year, width: 4), Self.pad(day.month), Self.pad(day.day)].joined(separator: "-")
        let second = secondsOfDay % Self.secondsPerMinute
        return date + "T" + [hour, minute, second].map { Self.pad($0) }.joined(separator: ":")
    }

    private static func pad(_ value: Int, width: Int = 2) -> String {
        let digits = String(value)
        return String(repeating: "0", count: max(0, width - digits.count)) + digits
    }
}

/// RFC 3339 글을 앞에서부터 읽는다.
private struct RFC3339Scanner {
    private var rest: Substring.UTF8View

    init(_ text: String) {
        rest = text[...].utf8
    }

    var isAtEnd: Bool { rest.isEmpty }

    mutating func number(digits: Int) -> Int? {
        let head = rest.prefix(digits)
        guard head.count == digits, head.allSatisfy(Self.isDigit) else { return nil }
        rest = rest.dropFirst(digits)
        return head.reduce(0) { $0 * 10 + Int($1 - UInt8(ascii: "0")) }
    }

    mutating func skip(_ character: Unicode.Scalar) -> Bool {
        guard rest.first == UInt8(ascii: character) else { return false }
        rest = rest.dropFirst()
        return true
    }

    /// `hh:mm`을 초로 읽는다.
    mutating func time() -> Int? {
        guard let hour = number(digits: 2), hour < 24, skip(":"),
              let minute = number(digits: 2), minute < 60 else { return nil }
        return hour * 3600 + minute * 60
    }

    /// `.123`을 건너뛴다. 없으면 그대로 둔다. 점만 있으면 false다.
    mutating func skipFraction() -> Bool {
        guard skip(".") else { return true }
        let digits = rest.prefix(while: Self.isDigit)
        rest = rest.dropFirst(digits.count)
        return !digits.isEmpty
    }

    /// `Z`나 `+09:00`.
    mutating func utcOffset() -> Int? {
        if skip("Z") { return 0 }
        if skip("+") { return time() }
        return skip("-") ? time().map { -$0 } : nil
    }

    private static func isDigit(_ byte: UInt8) -> Bool {
        (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(byte)
    }
}
