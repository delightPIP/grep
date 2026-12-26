import CommonDomain
import Testing

/// Foundation 없이 하는 날짜 셈(ARC-007, F22).
struct CalendarDayTests {
    @Test(arguments: [
        (CalendarDay(year: 1970, month: 1, day: 1), 0),
        (CalendarDay(year: 1969, month: 12, day: 31), -1),
        (CalendarDay(year: 2000, month: 2, day: 29), 11_016),
        (CalendarDay(year: 2026, month: 11, day: 28), 20_785),
    ])
    func 날짜가있을때_날수로바꿨다되돌리면_같은날인지(day: CalendarDay, days: Int) {
        // given, when
        let restored = CalendarDay(daysSinceEpoch: days)

        // then
        #expect(day.daysSinceEpoch == days)
        #expect(restored == day)
    }

    @Test(arguments: [
        (CalendarDay(year: 2026, month: 11, day: 23), 0),
        (CalendarDay(year: 2026, month: 11, day: 28), 5),
        (CalendarDay(year: 2026, month: 11, day: 29), 6),
        (CalendarDay(year: 1969, month: 12, day: 29), 0),
    ])
    func 날짜가있을때_요일을물으면_월요일부터지난날수인지(day: CalendarDay, expected: Int) {
        // given, when
        let days = day.daysSinceMonday

        // then
        #expect(days == expected)
    }

    @Test(arguments: [
        (1, CalendarDay(year: 2027, month: 1, day: 1)),
        (0, CalendarDay(year: 2026, month: 12, day: 1)),
        (-1, CalendarDay(year: 2026, month: 11, day: 1)),
        (-12, CalendarDay(year: 2025, month: 12, day: 1)),
    ])
    func 십이월중간일때_달을옮기면_해를넘겨그달첫날인지(months: Int, expected: CalendarDay) {
        // given
        let day = CalendarDay(year: 2026, month: 12, day: 26)

        // when
        let moved = day.startOfMonth(adding: months)

        // then
        #expect(moved == expected)
    }

    @Test func 윤년이월말일때_하루를더하면_삼월첫날인지() {
        // given
        let day = CalendarDay(year: 2028, month: 2, day: 29)

        // when
        let next = day.adding(days: 1)

        // then
        #expect(next == CalendarDay(year: 2028, month: 3, day: 1))
    }
}
