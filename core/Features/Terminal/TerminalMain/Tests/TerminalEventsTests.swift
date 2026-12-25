import FeatureTerminal
import FeatureTerminalInterface
import HandoffTesting
import Testing

@MainActor
struct TerminalEventsTests {
    @Test func 고른자료복사에성공했을때_이벤트를보면_pick방식으로handoff_copied를보내는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach(itemCount: 5)
        await fixture.pick([30, 25])

        // when
        await fixture.submit("넘기기")
        await fixture.respond(\.composeHandoff, TerminalFixture.composed(TerminalFixture.handoff([30, 25])))

        // then
        #expect(fixture.stubs.reportHandoffCopied.received == [ReportHandoffCopiedCall(numbers: [30, 25], method: .pick)])
    }

    @Test func 클립보드복사가거부됐을때_넘기기를하면_이벤트를보내지않는지() async {
        // given
        let fixture = TerminalFixture()
        fixture.stubs.copyHandoffText.outcome = false
        await fixture.attach(itemCount: 5)
        await fixture.pick([30])

        // when
        await fixture.submit("넘기기")
        await fixture.respond(\.composeHandoff, TerminalFixture.composed(TerminalFixture.handoff([30])))

        // then
        #expect(fixture.stubs.reportHandoffCopied.received.isEmpty)
    }

    @Test func 이벤트보고가끝나지않았을때_화면상태를보면_기다리지않고복사됨줄만찍는지() async {
        // given
        let fixture = TerminalFixture()
        fixture.stubs.reportHandoffCopied.outcome = nil
        await fixture.attach(itemCount: 5)
        await fixture.pick([30])

        // when
        await fixture.submit("넘기기")
        await fixture.respond(\.composeHandoff, TerminalFixture.composed(TerminalFixture.handoff([30])))

        // then
        #expect(fixture.stubs.reportHandoffCopied.waitingCount == 1)
        #expect(!fixture.state.isOffline)
        #expect(fixture.state.lines.last == .handedOff(result: TerminalFixture.handoff([30])))
    }
}
