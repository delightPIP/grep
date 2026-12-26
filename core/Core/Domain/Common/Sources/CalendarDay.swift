/// 시각 없는 그레고리력 날짜. 시간대를 모르며 날짜 셈만 한다(ARC-007 날짜 묶음, F22 시점 낱말).
public struct CalendarDay: Equatable, Sendable {
    private static let daysPerWeek = 7
    private static let monthsPerYear = 12
    /// 1970-01-01은 목요일이라 월요일에서 3일 지났다.
    private static let epochDaysSinceMonday = 3
    /// 윤년이 되풀이되는 주기.
    private static let yearsPerEra = 400
    private static let daysPerEra = 146_097
    /// 0000-03-01부터 1970-01-01까지의 날수.
    private static let epochOffset = 719_468

    public let year: Int
    /// 1~12.
    public let month: Int
    /// 1부터.
    public let day: Int

    /// 실제로 있는 날짜인지는 부르는 쪽이 확인한다.
    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// 1970-01-01부터 [days]일 지난 날. 400년(146097일) 주기와 3월에 시작하는 해로 센다
    /// (https://howardhinnant.github.io/date_algorithms.html `civil_from_days`).
    public init(daysSinceEpoch days: Int) {
        let shifted = days + Self.epochOffset
        let era = shifted.flooredQuotient(by: Self.daysPerEra)
        let dayOfEra = shifted - era * Self.daysPerEra
        let yearOfEra = (dayOfEra - dayOfEra / 1460 + dayOfEra / 36_524 - dayOfEra / 146_096) / 365
        let dayOfYear = dayOfEra - (365 * yearOfEra + yearOfEra / 4 - yearOfEra / 100)
        let monthFromMarch = (5 * dayOfYear + 2) / 153
        let month = monthFromMarch < 10 ? monthFromMarch + 3 : monthFromMarch - 9
        self.init(
            year: yearOfEra + era * Self.yearsPerEra + (month <= 2 ? 1 : 0),
            month: month,
            day: dayOfYear - (153 * monthFromMarch + 2) / 5 + 1
        )
    }

    /// 1970-01-01부터 지난 날수(`days_from_civil`).
    public var daysSinceEpoch: Int {
        let yearFromMarch = month <= 2 ? year - 1 : year
        let era = yearFromMarch.flooredQuotient(by: Self.yearsPerEra)
        let yearOfEra = yearFromMarch - era * Self.yearsPerEra
        let dayOfYear = (153 * (month > 2 ? month - 3 : month + 9) + 2) / 5 + day - 1
        let dayOfEra = yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear
        return era * Self.daysPerEra + dayOfEra - Self.epochOffset
    }

    /// 그 주 월요일부터 지난 날수. 월요일이면 0이다. 주는 월요일에 시작한다(ARC-007).
    public var daysSinceMonday: Int {
        let days = daysSinceEpoch + Self.epochDaysSinceMonday
        return days - days.flooredQuotient(by: Self.daysPerWeek) * Self.daysPerWeek
    }

    public func adding(days: Int) -> CalendarDay {
        CalendarDay(daysSinceEpoch: daysSinceEpoch + days)
    }

    /// 이 달에서 [months]달 옮긴 달의 1일.
    public func startOfMonth(adding months: Int = 0) -> CalendarDay {
        let index = year * Self.monthsPerYear + month - 1 + months
        let movedYear = index.flooredQuotient(by: Self.monthsPerYear)
        return CalendarDay(year: movedYear, month: index - movedYear * Self.monthsPerYear + 1, day: 1)
    }
}

extension BinaryInteger {
    /// 음수도 아래로 내리는 나눗셈. `/`는 0 쪽으로 자른다.
    func flooredQuotient(by divisor: Self) -> Self {
        let quotient = self / divisor
        return self % divisor < 0 ? quotient - 1 : quotient
    }
}
