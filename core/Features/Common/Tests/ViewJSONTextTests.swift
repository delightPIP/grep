import PresentationCommon
import Testing

/// 화면 계약 JSON을 글로 쓰고 읽기(ADR-0018). 셸과 기기 기록이 이 글을 주고받는다.
struct ViewJSONTextTests {
    @Test func 모든모양이든값일때_글로썼다읽으면_그대로인지() {
        // given
        let json = ViewJSON.object([
            "null": .null, "bool": .bool(true), "int": .int(-3), "string": .string("줄\n바꿈 \"따옴표\" \\ / 😀"),
            "array": .array([.int(1), .object([:]), .array([])]),
        ])

        // when
        let restored = ViewJSON(text: json.text)

        // then
        #expect(restored == json)
    }

    @Test func 키가여럿일때_글로쓰면_키를정렬하는지() {
        // given
        let json = ViewJSON.object(["b": .int(1), "a": .null, "c": .strings(["x"])])

        // when
        let text = json.text

        // then
        #expect(text == #"{"a":null,"b":1,"c":["x"]}"#)
    }

    /// Foundation의 `JSONEncoder`가 남긴 기록(`/`를 `\/`로 쓴다)과 셸이 보낸 글을 읽는다.
    @Test(arguments: [
        (#""https:\/\/a.test""#, ViewJSON.string("https://a.test")), (#""\uac00""#, .string("가")),
        (" [1, 2.0, 1e2] ", .ints([1, 2, 100])), ("true", .bool(true)), ("{}", .object([:])),
    ])
    func 다른곳에서쓴글일때_읽으면_같은값인지(text: String, expected: ViewJSON) {
        // given, when
        let json = ViewJSON(text: text)

        // then
        #expect(json == expected)
    }

    @Test(arguments: ["", "{", "[1,]", "1.5", #"{"a":[1.5]}"#, "1e400", "{} {}", "nul"])
    func 깨졌거나정수가아닌수가든글일때_읽으면_nil인지(text: String) {
        // given, when
        let json = ViewJSON(text: text)

        // then
        #expect(json == nil)
    }
}
