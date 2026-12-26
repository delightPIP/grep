import CommonDomain
import SearchDomain
import SearchTesting
import Testing

/// 시점 낱말 → 기기 시간대의 구간(#114, F22).
@MainActor
struct PeriodParserTests {
    @Test func 기준일이목요일일때_시점낱말을파싱하면_한국시간월요일시작반열린구간을돌려주는지() {
        // given: 2026-11-26(목) 한국 시간
        let calendar = FakeDeviceCalendar(today: CalendarDay(year: 2026, month: 11, day: 26))

        // when
        let thisWeek = PeriodParser.parse("이번주", calendar: calendar)
        let lastWeek = PeriodParser.parse("지난주", calendar: calendar)
        let threeWeeksAgo = PeriodParser.parse("3주전", calendar: calendar)
        let lastMonth = PeriodParser.parse("지난달", calendar: calendar)
        let nov = PeriodParser.parse("11월", calendar: calendar)
        let dec = PeriodParser.parse("12월", calendar: calendar)

        // then
        #expect(thisWeek == Period(label: "이번주", from: "2026-11-23T00:00:00+09:00", to: "2026-11-30T00:00:00+09:00"))
        #expect(lastWeek == Period(label: "지난주", from: "2026-11-16T00:00:00+09:00", to: "2026-11-23T00:00:00+09:00"))
        #expect(threeWeeksAgo == Period(label: "3주전", from: "2026-11-02T00:00:00+09:00", to: "2026-11-09T00:00:00+09:00"))
        #expect(lastMonth == Period(label: "지난달", from: "2026-10-01T00:00:00+09:00", to: "2026-11-01T00:00:00+09:00"))
        #expect(nov == Period(label: "11월", from: "2026-11-01T00:00:00+09:00", to: "2026-12-01T00:00:00+09:00"))
        #expect(dec == Period(label: "12월", from: "2025-12-01T00:00:00+09:00", to: "2026-01-01T00:00:00+09:00"))
    }

    @Test(arguments: [
        ("오늘", "2026-01-01T00:00:00+09:00", "2026-01-02T00:00:00+09:00"),
        ("어제", "2025-12-31T00:00:00+09:00", "2026-01-01T00:00:00+09:00"),
        ("이번달", "2026-01-01T00:00:00+09:00", "2026-02-01T00:00:00+09:00"),
        ("지난달", "2025-12-01T00:00:00+09:00", "2026-01-01T00:00:00+09:00"),
        ("52주전", "2024-12-30T00:00:00+09:00", "2025-01-06T00:00:00+09:00"),
    ])
    func 새해첫날일때_시점낱말을읽으면_해를넘긴구간을돌려주는지(word: String, from: String, to: String) {
        // given: 2026-01-01(목)
        let parsePeriod = ParsePeriodUseCaseImpl(calendar: FakeDeviceCalendar(today: CalendarDay(year: 2026, month: 1, day: 1)))

        // when
        let period = parsePeriod.execute(word)

        // then
        #expect(period == Period(label: word, from: from, to: to))
    }

    @Test(arguments: ["", "언젠가", "주전", "0주전", "53주전", "-1주전", "월", "0월", "13월", "１월", "오늘 "])
    func 시점이아닌낱말일때_읽으면_nil인지(word: String) {
        // given
        let parsePeriod = ParsePeriodUseCaseImpl(calendar: FakeDeviceCalendar())

        // when
        let period = parsePeriod.execute(word)

        // then
        #expect(period == nil)
    }
}
