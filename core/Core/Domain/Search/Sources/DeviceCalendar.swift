import CommonDomain

/// 사용자 기기의 날짜와 시간대. 날짜 묶음(ARC-007)과 시점 낱말(F22)의 경계를 여기서 얻는다.
public protocol DeviceCalendar: Sendable {
    /// 기기 시간대의 오늘.
    var today: CalendarDay { get }
    /// 서버에 보내는 IANA 시간대 이름(예 `Asia/Seoul`).
    var timeZoneID: String { get }
    /// 그 날이 시작하는 때. 0시가 없는 날(서머타임 시작)은 그날의 첫 순간이다.
    func start(of day: CalendarDay) -> ZonedInstant
}
