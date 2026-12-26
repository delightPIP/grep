/// 시점 낱말(`오늘`·`지난주`·`3주전`·`10월`)을 기기 시간대의 구간으로 읽는다(#114, F22). 시점이 아니면 nil.
@MainActor
public protocol ParsePeriodUseCase {
    func execute(_ word: String) -> Period?
}

public struct ParsePeriodUseCaseImpl: ParsePeriodUseCase {
    private let calendar: any DeviceCalendar

    public init(calendar: any DeviceCalendar) {
        self.calendar = calendar
    }

    public func execute(_ word: String) -> Period? {
        PeriodParser.parse(word, calendar: calendar)
    }
}
