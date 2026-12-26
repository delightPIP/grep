import Foundation
import Testing
import TimeInfrastructure

/// 기기 시간대와 서버에 보내는 이름(ARC-007, F22).
struct DeviceTimeTests {
    @Test func 기기의시간대를쓰면_값을굳히지않고기기설정을따라가는지() {
        // given, when
        let time = DeviceTime.system

        // then: 따라가는 시간대는 굳은 시간대(`.current`)와 같지 않다
        #expect(time.timeZone == .autoupdatingCurrent)
    }

    #if canImport(Darwin)
    /// 앱은 `PlatformServices`를 시작할 때 한 번 만든다. 켜 둔 채 시간대를 옮겨도 시점 낱말이 맞아야 한다.
    @Test func 앱을켜둔채일때_기기시간대가바뀌면_오프셋과이름이함께바뀌는지() throws {
        // given
        let original = ProcessInfo.processInfo.environment["TZ"]
        defer { Self.setProcessTimeZone(original) }
        Self.setProcessTimeZone("Asia/Seoul")
        let time = DeviceTime.system
        try #require(time.timeZoneID == "Asia/Seoul")

        // when
        Self.setProcessTimeZone("Pacific/Kiritimati")

        // then
        #expect(time.timeZone.secondsFromGMT() == 14 * 3600)
        #expect(time.timeZoneID == "Pacific/Kiritimati")
    }

    private static func setProcessTimeZone(_ identifier: String?) {
        if let identifier { setenv("TZ", identifier, 1) } else { unsetenv("TZ") }
        NSTimeZone.resetSystemTimeZone()
    }
    #endif

    @Test(arguments: [(String?.none, "Asia/Seoul"), ("Asia/Tokyo", "Asia/Tokyo")])
    func 시간대이름을따로주거나안줄때_이름을물으면_준이름이먼저인지(given: String?, expected: String) throws {
        // given
        let seoul = try #require(TimeZone(identifier: "Asia/Seoul"))

        // when
        let time = DeviceTime(timeZone: seoul, timeZoneID: given, now: { Date() })

        // then
        #expect(time.timeZoneID == expected)
    }
}
