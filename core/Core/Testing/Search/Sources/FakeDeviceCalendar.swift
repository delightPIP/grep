import CommonDomain
import SearchDomain

/// 오늘과 시간대를 고정한 `DeviceCalendar`. 서머타임이 없는 시간대만 흉내 낸다.
public struct FakeDeviceCalendar: DeviceCalendar {
    /// 2026-11-28(토).
    public static let defaultToday = CalendarDay(year: 2026, month: 11, day: 28)
    /// 한국 시간.
    public static let defaultUTCOffsetSeconds = 9 * 3600

    public let today: CalendarDay
    public let timeZoneID: String
    private let utcOffsetSeconds: Int

    public init(
        today: CalendarDay = defaultToday,
        timeZoneID: String = "Asia/Seoul",
        utcOffsetSeconds: Int = defaultUTCOffsetSeconds
    ) {
        self.today = today
        self.timeZoneID = timeZoneID
        self.utcOffsetSeconds = utcOffsetSeconds
    }

    public func start(of day: CalendarDay) -> ZonedInstant {
        ZonedInstant(day: day, utcOffsetSeconds: utcOffsetSeconds)
    }
}
