import SearchDomain
import SearchTesting
import Testing

@testable import SearchData

/// #168 보관함 거르기를 요청으로 바꾸기(ARC-007).
struct ArchiveQueryTests {
    /// 2026-11-28(토), 한국 시간.
    private static let seoul = FakeDeviceCalendar()

    private func request(_ filter: ArchiveFilter, calendar: FakeDeviceCalendar = seoul) -> ArchiveRequest? {
        ArchiveQuery.request(for: filter, calendar: calendar)
    }

    @Test(arguments: [
        (ArchiveFilter.all, ArchiveRequest.items(conditions: [])),
        (.auto(group: .format, value: "image"), .items(conditions: [.kind("image")])),
        (.auto(group: .source, value: "direct"), .items(conditions: [.source("direct")])),
        (.auto(group: .source, value: "docs.toss.im"), .items(conditions: [.source("docs.toss.im")])),
        (.auto(group: .tag, value: "결제"), .items(conditions: [.tag("결제")])),
        (.bundle(name: "결제"), .bundle(name: "결제")),
    ])
    func 거르기를골랐을때_요청으로바꾸면_서버조건이되는지(filter: ArchiveFilter, expected: ArchiveRequest) {
        // given, when
        let built = request(filter)

        // then
        #expect(built == expected)
    }

    @Test(arguments: [
        ("today", ArchiveCondition.from("2026-11-27T15:00:00Z")),
        ("week", .from("2026-11-22T15:00:00Z")),
        ("month", .from("2026-10-31T15:00:00Z")),
        ("earlier", .to("2026-10-31T15:00:00Z")),
    ])
    func 날짜묶음을골랐을때_요청으로바꾸면_기기시간대의시작시각을보내는지(value: String, condition: ArchiveCondition) {
        // given, when
        let built = request(.auto(group: .date, value: value))

        // then: 서버 날짜 묶음은 각 구간 시작 0시 이상을 센다. 그 전은 이번 달 1일 0시 미만(ARC-007 값).
        #expect(built == .items(conditions: [condition]))
    }

    @Test func 기기시간대가UTC일때_오늘을고르면_UTC0시를보내는지() {
        // given, when
        let built = request(.auto(group: .date, value: "today"), calendar: FakeDeviceCalendar(timeZoneID: "UTC", utcOffsetSeconds: 0))

        // then
        #expect(built == .items(conditions: [.from("2026-11-28T00:00:00Z")]))
    }

    @Test func 찾아둔검색을골랐을때_요청으로바꾸면_찾기조건이되는지() {
        // given, when
        let built = request(.savedSearch(query: "결제 #swift"))

        // then
        #expect(built == .search(SearchQuery(text: "결제 #swift", words: "결제", tags: ["swift"]), period: nil))
    }

    @Test(arguments: [
        ArchiveFilter.auto(group: .date, value: "yesterday"),
        .auto(group: .format, value: "video"),
        .savedSearch(query: "#"),
    ])
    func 모르는값일때_요청으로바꾸면_nil인지(filter: ArchiveFilter) {
        // given, when
        let built = request(filter)

        // then
        #expect(built == nil)
    }

    // MARK: 날짜와 함께 거르기(#278)

    private func period(_ label: String) throws -> [ArchiveCondition] {
        let period = try #require(PeriodParser.parse(label, calendar: Self.seoul))
        return [.from(period.from), .to(period.to)]
    }

    @Test func 형식과날짜를함께골랐을때_요청으로바꾸면_형식과터미널시점과같은구간을함께보내는지() throws {
        // given: `지난주` + `이미지`(#278). 날짜 낱말은 터미널 시점(F22)과 같다
        let filter = ArchiveFilter.auto(group: .format, value: "image")

        // when
        let built = ArchiveQuery.request(for: filter, period: "지난주", calendar: Self.seoul)

        // then
        #expect(try built == .items(conditions: [.kind("image")] + period("지난주")))
    }

    @Test func 전체에날짜만골랐을때_요청으로바꾸면_날짜구간만보내는지() throws {
        // given, when
        let built = ArchiveQuery.request(for: .all, period: "10월", calendar: Self.seoul)

        // then
        #expect(try built == .items(conditions: period("10월")))
    }

    @Test func 모르는날짜낱말이면_요청으로바꾸면_nil인지() {
        // given, when
        let built = ArchiveQuery.request(for: .all, period: "언젠가", calendar: Self.seoul)

        // then
        #expect(built == nil)
    }
}
