import CommonDomain
import Testing

/// RFC 3339 시각 읽고 쓰기(ARC-004 규칙 7, ARC-007).
struct ZonedInstantTests {
    /// 2026-11-28(토) 00:00 한국 시간.
    private static let seoulMidnight = ZonedInstant(epochSeconds: 1_795_791_600, utcOffsetSeconds: 9 * 3600)

    @Test func 한국시간0시일때_글로쓰면_오프셋꼴과UTC꼴이같은때인지() {
        // given
        let instant = Self.seoulMidnight

        // when, then
        #expect(instant.rfc3339 == "2026-11-28T00:00:00+09:00")
        #expect(instant.rfc3339UTC == "2026-11-27T15:00:00Z")
    }

    @Test(arguments: [
        (-(3 * 3600 + 30 * 60), "2026-11-27T11:30:00-03:30"), (0, "2026-11-27T15:00:00+00:00"),
    ])
    func 다른시간대로볼때_글로쓰면_부호와분까지적는지(offset: Int, expected: String) {
        // given
        let instant = Self.seoulMidnight.at(utcOffsetSeconds: offset)

        // when
        let text = instant.rfc3339

        // then
        #expect(text == expected)
    }

    @Test(arguments: [
        "2026-11-28T00:00:00+09:00", "2026-11-27T15:00:00Z", "2026-11-27T15:00:00.123Z", "2026-11-27T11:30:00.5-03:30",
    ])
    func RFC3339글일때_읽으면_같은때인지(text: String) {
        // given, when
        let instant = ZonedInstant(rfc3339: text)

        // then: 1초 밑은 버린다
        #expect(instant?.epochSeconds == Self.seoulMidnight.epochSeconds)
    }

    /// 32비트 `Int`(웹)로 세면 넘치는 때다. 64비트 호스트에서는 값만 본다.
    @Test(arguments: ["2038-01-19T03:14:08Z", "9999-12-31T23:59:59Z", "0001-01-01T00:00:00Z"])
    func 초가32비트를넘는때일때_읽고다시쓰면_같은글인지(text: String) {
        // given, when
        let instant = ZonedInstant(rfc3339: text)

        // then
        #expect(instant?.rfc3339UTC == text)
    }

    @Test(arguments: [
        "", "읽을 수 없음", "2026-11-28", "2026-11-28T00:00:00", "2026-13-01T00:00:00Z", "2026-02-30T00:00:00Z",
        "2026-11-28T24:00:00Z", "2026-11-28T00:60:00Z", "2026-11-28T00:00:00.Z", "2026-11-28T00:00:00+9:00",
        "2026-11-28 00:00:00Z", "2026-11-28T00:00:00Zx", "+026-11-28T00:00:00Z",
    ])
    func RFC3339꼴이아닐때_읽으면_nil인지(text: String) {
        // given, when
        let instant = ZonedInstant(rfc3339: text)

        // then
        #expect(instant == nil)
    }
}
