#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

import CommonDomain
import SearchDomain
import TimeInfrastructure

/// `DeviceCalendar`를 기기 시간대와 지금 시각으로 채운다.
public struct DeviceCalendarImpl: DeviceCalendar {
    private static let noonSeconds = 43_200

    private let deviceTime: DeviceTime

    public init(deviceTime: DeviceTime) {
        self.deviceTime = deviceTime
    }

    public var timeZoneID: String { deviceTime.timeZoneID }

    public var today: CalendarDay { instant(deviceTime.now()).day }

    public func start(of day: CalendarDay) -> ZonedInstant {
        // 정오는 서머타임이 바뀌는 날에도 그날 안에 있다. 거기서 그날의 시작을 찾는다.
        let noonUTC = ZonedInstant(day: day, secondsOfDay: Self.noonSeconds, utcOffsetSeconds: 0)
        let noon = Date(timeIntervalSince1970: Double(noonUTC.epochSeconds))
        let offset = deviceTime.timeZone.secondsFromGMT(for: noon)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = deviceTime.timeZone
        return instant(calendar.startOfDay(for: noon.addingTimeInterval(-Double(offset))))
    }

    private func instant(_ date: Date) -> ZonedInstant {
        ZonedInstant(
            epochSeconds: Int64(date.timeIntervalSince1970.rounded(.down)),
            utcOffsetSeconds: deviceTime.timeZone.secondsFromGMT(for: date)
        )
    }
}
