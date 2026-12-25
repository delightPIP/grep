import AccountDomain
import CommonDomain
import ConnectionDomain
import FeatureLoggedInInterface
import Testing

/// LoggedIn 컨테이너 테스트(ACC-001 규칙 6·7, COM-009 규칙 2). 자식 화면은 대역이고, 실제 화면까지 이은 흐름은 `GrepAppRootTests`가 본다.
@Suite(.timeLimit(.minutes(1)))
@MainActor
final class LoggedInTests {
    private let fixture = LoggedInFixture()

    // MARK: 화면 진입과 자료 수

    @Test func 되살릴줄없이만들었을때_화면에붙으면_줄을되살리지않고자료수를한번받는지() async {
        // given
        let terminal = fixture.terminal.handle

        // when
        await fixture.attach()

        // then
        #expect(terminal.restoredInputs.isEmpty)
        #expect(fixture.itemCount.received.count == 1)
    }

    @Test func 같은계정의되살릴줄과함께만들었을때_화면에붙으면_터미널에그줄을되살리는지() async {
        // given
        let restored = PendingInput(text: "찾기 결제", subject: "user-a")

        // when
        await fixture.attach(pendingInput: restored)

        // then
        #expect(fixture.terminal.handle.restoredInputs == ["찾기 결제"])
    }

    @Test(arguments: ["user-b", nil])
    func 되살릴줄과함께만들었을때_지금계정이다르거나모르면_줄을되살리지않는지(subject: String?) async {
        // given
        fixture.session.outcome = .some(.init(subject: subject))

        // when
        await fixture.attach(pendingInput: PendingInput(text: "찾기 결제", subject: "user-a"))

        // then
        #expect(fixture.terminal.handle.restoredInputs.isEmpty)
    }

    @Test func 자료수를기다릴때_자료수를받으면_터미널에그수를넘기는지() async {
        // given
        await fixture.attach()

        // when
        await fixture.respondItemCount(.success(34))

        // then
        #expect(fixture.terminal.handle.itemCounts == [34])
        #expect(fixture.listener.expiredPending.isEmpty)
    }

    @Test func 로그인한세션이없을때_화면에붙으면_자료수를받지않고되살릴줄그대로만료를알리는지() async {
        // given
        fixture.session.outcome = .some(nil)
        let restored = PendingInput(text: "찾기 결제", subject: "user-a")

        // when
        await fixture.attach(pendingInput: restored)

        // then
        #expect(fixture.itemCount.received.isEmpty)
        #expect(fixture.listener.expiredPending == [restored])
    }

    @Test func 입력줄에글을치던중일때_자료수를받다세션이만료되면_치던줄과함께만료를알리는지() async {
        // given
        await fixture.attach()
        fixture.terminal.handle.input = "찾기 온보"

        // when
        await fixture.respondItemCount(.sessionExpired)

        // then
        #expect(fixture.listener.expiredPending == [PendingInput(text: "찾기 온보", subject: "user-a")])
    }

    @Test(arguments: [FetchOutcome<Int>.failed, .cancelled])
    func 자료수를기다릴때_받지못하면_만료로보지않고터미널을그대로두는지(outcome: FetchOutcome<Int>) async {
        // given
        await fixture.attach()

        // when
        await fixture.respondItemCount(outcome)

        // then
        #expect(fixture.terminal.handle.itemCounts.isEmpty)
        #expect(fixture.notices.received.isEmpty)
        #expect(fixture.listener.expiredPending.isEmpty)
    }

    @Test func 자료수를받았을때_끊긴연결알림이있으면_터미널에넘기는지() async {
        // given
        let notices = [ConnectionNotice(client: "Claude", reason: .expired)]
        fixture.notices.outcome = notices
        await fixture.attach()

        // when
        await fixture.respondItemCount(.success(34))

        // then
        #expect(fixture.terminal.handle.notices == [notices])
    }

    @Test func 자료수를기다릴때_화면이떼어지면_늦은응답을넘기지않는지() async {
        // given
        await fixture.attach()

        // when
        fixture.detach()
        await fixture.respondItemCount(.success(34))

        // then
        #expect(fixture.terminal.handle.itemCounts.isEmpty)
        #expect(fixture.listener.expiredPending.isEmpty)
    }

    // MARK: 터미널이 올린 일

    @Test func 터미널이만료를알릴때_친줄이함께오면_계정과묶어부모에알리는지() async {
        // given
        await fixture.attachLoaded()

        // when
        fixture.terminal.listener?.didExpire(input: "최근")

        // then
        #expect(fixture.listener.expiredPending == [PendingInput(text: "최근", subject: "user-a")])
    }

    @Test func 터미널이떠있을때_로그아웃을요청하면_세션을끝내고부모에게알리는지() async {
        // given
        await fixture.attachLoaded()

        // when
        await fixture.requestSignOut()

        // then
        #expect(fixture.signOut.received.count == 1)
        #expect(fixture.listener.signOutCount == 1)
    }

    @Test func 로그아웃을한번요청했을때_또요청하면_세션을한번만끝내는지() async {
        // given
        await fixture.attachLoaded()
        await fixture.requestSignOut()

        // when
        await fixture.requestSignOut()

        // then
        #expect(fixture.signOut.received.count == 1)
        #expect(fixture.listener.signOutCount == 1)
    }

    @Test func 자료수를기다리는중에로그아웃했을때_세션만료로답하면_만료가아니라로그아웃으로알리는지() async {
        // given
        await fixture.attach()
        await fixture.requestSignOut()

        // when
        await fixture.respondItemCount(.sessionExpired)

        // then
        #expect(fixture.listener.signOutCount == 1)
        #expect(fixture.listener.expiredPending.isEmpty)
    }

    // MARK: 모든 기기에서 로그아웃(ACC-002 규칙 4)

    @Test func 모든기기로그아웃을기다릴때_끝나면_부모에게한번알리는지() async {
        // given
        await fixture.attachLoaded()
        await fixture.requestSignOutEverywhere()

        // when
        await fixture.respondSignOutEverywhere(.success)

        // then
        #expect(fixture.listener.signOutEverywhereCount == 1)
        #expect(fixture.terminal.handle.signOutEverywhereFailures.isEmpty)
    }

    @Test(arguments: [CommandFailure.disconnected, .serverError])
    func 모든기기로그아웃을기다릴때_실패하면_로그아웃하지않고터미널에이유를넘기는지(reason: CommandFailure) async {
        // given: 하나라도 끊지 못하면 이 기기의 세션은 그대로 둔다
        await fixture.attachLoaded()
        await fixture.requestSignOutEverywhere()

        // when
        await fixture.respondSignOutEverywhere(.failed(reason))

        // then
        #expect(fixture.terminal.handle.signOutEverywhereFailures == [reason])
        #expect(fixture.listener.signOutEverywhereCount == 0)
    }

    @Test(arguments: [SignOutEverywhereOutcome.failed(.disconnected), .cancelled])
    func 모든기기로그아웃이끝나지않았을때_다시요청하면_처음부터다시하는지(first: SignOutEverywhereOutcome) async {
        // given
        await fixture.attachLoaded()
        await fixture.requestSignOutEverywhere()
        await fixture.respondSignOutEverywhere(first)

        // when
        await fixture.requestSignOutEverywhere()
        await fixture.respondSignOutEverywhere(.success)

        // then
        #expect(fixture.signOutEverywhere.received.count == 2)
        #expect(fixture.listener.signOutEverywhereCount == 1)
    }

    @Test func 모든기기로그아웃을기다릴때_세션이만료되면_되살릴줄없이만료를알리는지() async {
        // given
        await fixture.attachLoaded()
        await fixture.requestSignOutEverywhere()

        // when
        await fixture.respondSignOutEverywhere(.sessionExpired)

        // then
        #expect(fixture.listener.expiredPending == [nil])
        #expect(fixture.listener.signOutEverywhereCount == 0)
    }
}
