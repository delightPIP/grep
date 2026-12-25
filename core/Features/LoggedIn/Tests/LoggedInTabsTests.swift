import FeatureLoggedInInterface
import Testing
import TimeTesting

/// #168 컨테이너가 터미널의 변화 알림을 보관함·설정에 잇고, 탭의 만료를 부모에 올리는지.
@Suite(.timeLimit(.minutes(1)))
@MainActor
final class LoggedInTabsTests {
    private let fixture = LoggedInFixture()

    @Test func 터미널이떠있을때_자료가바뀌면_보관함에만다시받으라고하는지() async {
        // given
        await fixture.attachLoaded()

        // when
        fixture.terminal.listener?.didChangeItems()

        // then
        #expect(fixture.archive.handle.refreshCount == 1)
        #expect(fixture.settings.handle.refreshConnectionsCount == 0)
    }

    @Test func 터미널이떠있을때_연결이바뀌면_설정에만다시받으라고하는지() async {
        // given
        await fixture.attachLoaded()

        // when
        fixture.terminal.listener?.didChangeConnections()

        // then
        #expect(fixture.settings.handle.refreshConnectionsCount == 1)
        #expect(fixture.archive.handle.refreshCount == 0)
    }

    @Test func 보관함에서고른번호를넘겼을때_실패하고다시성공하면_보관함에오류를보였다가지우는지() async {
        // given
        await fixture.attachLoaded()

        // when
        fixture.terminal.listener?.didFailPick(command: "고르기 25")
        fixture.terminal.listener?.didSucceedPick()

        // then
        #expect(fixture.archive.handle.pickErrors == ["고르기 25"])
        #expect(fixture.archive.handle.clearPickErrorCount == 1)
    }

    @Test func 휴지통에서되살렸다고알렸을때_자료수를받으면_터미널에새수를넘기는지() async {
        // given: U12-B-06
        await fixture.attachLoaded()
        fixture.settings.listener?.settingsDidRestoreItems()
        await runCurrent()

        // when
        await fixture.respondItemCount(.success(35))

        // then
        #expect(fixture.itemCount.received.count == 2)
        #expect(fixture.terminal.handle.itemCounts == [34, 35])
    }

    @Test func 휴지통에서되살렸다고알렸을때_세션이만료됐으면_치던줄과함께만료를알리는지() async {
        // given
        await fixture.attachLoaded()
        fixture.terminal.handle.input = "찾기 결제"
        fixture.settings.listener?.settingsDidRestoreItems()
        await runCurrent()

        // when
        await fixture.respondItemCount(.sessionExpired)

        // then
        #expect(fixture.listener.expiredInputs == ["찾기 결제"])
    }

    @Test(arguments: [true, false])
    func 입력줄에글을치던중일때_보관함이나설정이만료를알리면_치던줄과함께부모에만료를알리는지(isArchive: Bool) async {
        // given
        await fixture.attachLoaded()
        fixture.terminal.handle.input = "찾기 결제"

        // when
        if isArchive {
            fixture.archive.listener?.archiveDidExpire()
        } else {
            fixture.settings.listener?.settingsDidExpire()
        }

        // then
        #expect(fixture.listener.expiredPending == [PendingInput(text: "찾기 결제", subject: "user-a")])
    }
}
