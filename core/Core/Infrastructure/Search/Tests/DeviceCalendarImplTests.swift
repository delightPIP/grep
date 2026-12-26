import CommonDomain
import Foundation
import SearchInfrastructure
import Testing
import TimeInfrastructure

/// 기기 시간대의 오늘과 그날의 시작(ARC-007, F22).
struct DeviceCalendarImplTests {
    private static func calendar(_ timeZone: String, now: Double = 1_795_838_400) throws -> DeviceCalendarImpl {
        let timeZone = try #require(TimeZone(identifier: timeZone))
        return DeviceCalendarImpl(deviceTime: DeviceTime(timeZone: timeZone, now: { Date(timeIntervalSince1970: now) }))
    }

    /// 2026-11-27 23:30 UTC.
    @Test(arguments: [("Asia/Seoul", 28), ("UTC", 27), ("America/Los_Angeles", 27), ("Pacific/Kiritimati", 28)])
    func 같은순간일때_오늘을물으면_기기시간대의날짜인지(timeZone: String, day: Int) throws {
        // given
        let calendar = try Self.calendar(timeZone, now: 1_795_822_200)

        // when
        let today = calendar.today

        // then
        #expect(today == CalendarDay(year: 2026, month: 11, day: day))
        #expect(calendar.timeZoneID == TimeZone(identifier: timeZone)?.identifier)
    }

    @Test(arguments: [
        ("Asia/Seoul", CalendarDay(year: 2026, month: 11, day: 28), "2026-11-28T00:00:00+09:00"),
        ("Pacific/Kiritimati", CalendarDay(year: 2026, month: 11, day: 28), "2026-11-28T00:00:00+14:00"),
        ("Pacific/Pago_Pago", CalendarDay(year: 2026, month: 11, day: 28), "2026-11-28T00:00:00-11:00"),
        // 서머타임이 새벽 2시에 바뀌는 날과 그다음 날은 오프셋이 다르다.
        ("America/New_York", CalendarDay(year: 2026, month: 3, day: 8), "2026-03-08T00:00:00-05:00"),
        ("America/New_York", CalendarDay(year: 2026, month: 3, day: 9), "2026-03-09T00:00:00-04:00"),
        // 0시에 바뀌어 0시가 없는 날은 01시에 시작한다.
        ("America/Sao_Paulo", CalendarDay(year: 2018, month: 11, day: 4), "2018-11-04T01:00:00-02:00"),
    ])
    func 날짜가있을때_그날의시작을물으면_그시간대의첫순간인지(timeZone: String, day: CalendarDay, expected: String) throws {
        // given
        let calendar = try Self.calendar(timeZone)

        // when
        let start = calendar.start(of: day)

        // then
        #expect(start.rfc3339 == expected)
    }
}
