import FeatureTerminal
import FeatureTerminalInterface
import TerminalDomain
import GrepCore
import GrepCoreTesting
import Testing

@MainActor
struct TerminalSamplesTests {
    @Test func 샘플저장버튼을눌렀을때_서버가201로답하면_완료줄과목록을찍고건수를올리는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach(itemCount: 0)
        let sample1 = TerminalFixture.item(1)
        let sample2 = TerminalFixture.item(2)

        // when
        await fixture.send(.samplesRequested)
        await fixture.respond(status: 201, json: #"{"firstNumber":1,"lastNumber":8}"#)
        await fixture.respond(json: #"{"items":[\#(TerminalFixture.json(sample2)),\#(TerminalFixture.json(sample1))],"nextCursor":null}"#)

        // then
        #expect(fixture.transport.requests.first?.method == .post)
        #expect(fixture.transport.requests.first?.path == "/samples")
        #expect(fixture.state.itemCount == 8)
        #expect(fixture.state.lines.contains(.samplesSaved(firstNumber: 1, lastNumber: 8, items: [sample2, sample1])))
    }

    @Test func 이미샘플을받은계정일때_다시요청해200을받으면_건수를중복증가시키지않는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach(itemCount: 8)

        // when
        await fixture.send(.samplesRequested)
        await fixture.respond(status: 200, json: #"{"firstNumber":1,"lastNumber":8}"#)
        await fixture.respond(json: #"{"items":[],"nextCursor":null}"#)

        // then
        #expect(fixture.state.itemCount == 8)
        #expect(fixture.state.lines.contains(.samplesSaved(firstNumber: 1, lastNumber: 8, items: [])))
    }

    @Test func 받은샘플을모두버려자료가0건일때_다시요청해200을받으면_건수를올리지않는지() async {
        // given: 휴지통 자료는 건수에 넣지 않는다(ARC-010 규칙 1). 200은 서버가 아무것도 만들지 않았다는 답이다
        let fixture = TerminalFixture()
        await fixture.attach(itemCount: 0)

        // when
        await fixture.send(.samplesRequested)
        await fixture.respond(status: 200, json: #"{"firstNumber":1,"lastNumber":8}"#)
        await fixture.respond(json: #"{"items":[],"nextCursor":null}"#)

        // then
        #expect(fixture.state.itemCount == 0)
    }

    @Test func 자료수를아직모를때_다시요청해200을받으면_샘플수로채우는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach(itemCount: nil)

        // when
        await fixture.send(.samplesRequested)
        await fixture.respond(status: 200, json: #"{"firstNumber":1,"lastNumber":8}"#)
        await fixture.respond(json: #"{"items":[],"nextCursor":null}"#)

        // then
        #expect(fixture.state.itemCount == 8)
    }

    @Test func 샘플저장이실패했을때_요청하면_samplesFailed줄을찍는지() async {
        // given: ARC-010, U4-B-04·U10-B-05
        let fixture = TerminalFixture()
        await fixture.attach(itemCount: 0)

        // when
        await fixture.send(.samplesRequested)
        await fixture.respond(status: 500, json: "{}")

        // then
        #expect(fixture.state.lines.last == .samplesFailed)
    }

    @Test func 입력줄에글을치던중일때_입력보존실행을하면_입력줄이지워지지않는지() async {
        // given: U16-A-12
        let fixture = TerminalFixture()
        await fixture.attach(itemCount: 3)
        await fixture.send(.inputChanged(text: "치던 글"))

        // when
        await fixture.send(.submittedPreservingInput(text: "고르기 비우기"))

        // then
        #expect(fixture.state.input == "치던 글")
        #expect(fixture.state.lines.contains(.pickCleared(count: 0)))
    }
}
