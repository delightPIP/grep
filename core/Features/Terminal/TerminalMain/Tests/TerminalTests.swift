#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
import FeatureTerminalInterface
import FeatureTerminalTesting
import ItemDomain
import ItemTesting
import TerminalDomain
import Testing

@testable import FeatureTerminal

/// Terminal 피처 단독 테스트. 부모(컨테이너) 없이 돈다. 자료 수는 부모가 넘기는 값이라 테스트가 직접 넣는다.
@MainActor
struct TerminalTests {
    private let fixture = TerminalFixture()
    private var stubs: TerminalUseCaseStubs { fixture.stubs }
    private var listener: FakeTerminalListener { fixture.listener }
    private var view: FakeTerminalView { fixture.view }
    private var handle: (any TerminalHandle)? { fixture.handle }

    private func attach() async {
        await fixture.attach(itemCount: nil)
    }

    /// 부모가 자료 수(34)를 넘긴 터미널 화면.
    private func attachLoaded() async {
        await fixture.attach()
    }

    private func send(_ action: TerminalViewAction) async {
        await fixture.send(action)
    }

    // MARK: 부모가 넘기는 값(TerminalHandle)

    @Test func 터미널이떠있을때_부모가자료수를넘기면_상태줄에그수를그리는지() async {
        // given
        await attach()

        // when
        handle?.showItemCount(34)

        // then
        #expect(view.state == TerminalViewState(itemCount: 34))
    }

    @Test func 입력줄이비었을때_부모가되살릴줄을넘기면_입력줄에그줄을그리는지() async {
        // given
        await attach()

        // when
        handle?.restoreInput("찾기 결제")

        // then
        #expect(view.state == TerminalViewState(input: "찾기 결제"))
        #expect(handle?.input == "찾기 결제")
    }

    @Test func 입력줄에글을쳤을때_부모가되살릴줄을넘기면_친글을덮어쓰지않는지() async {
        // given
        await attach()
        await send(.inputChanged(text: "최근"))

        // when
        handle?.restoreInput("찾기 결제")

        // then
        #expect(view.state == TerminalViewState(input: "최근"))
    }

    @Test func 터미널이떠있을때_부모의요청이네트워크오류였다고하면_상태줄에연결끊김을두는지() async {
        // given
        await attach()

        // when
        handle?.observeReachability(false)

        // then
        #expect(view.state == TerminalViewState(isOffline: true))
    }

    // MARK: 부모에게 올리는 일(TerminalListener)

    @Test(arguments: ["로그아웃", "signout", "  로그아웃 "])
    func 터미널이떠있을때_로그아웃명령을치면_부모에게로그아웃을요청하는지(command: String) async {
        // given
        await attachLoaded()

        // when
        await send(.submitted(text: command))

        // then
        #expect(listener.signOutRequestCount == 1)
    }

    // MARK: 입력

    @Test func 터미널이떠있을때_입력줄이바뀌면_바뀐줄을그리는지() async {
        // given
        await attachLoaded()

        // when
        await send(.inputChanged(text: "찾"))

        // then
        #expect(view.state == TerminalViewState(itemCount: 34, input: "찾"))
    }

    @Test func 터미널이떠있을때_logout을치면_로그아웃하지않고없는명령으로그리는지() async {
        // given
        await attachLoaded()
        await send(.inputChanged(text: "logout"))

        // when
        await send(.submitted(text: "logout"))

        // then
        #expect(listener.signOutRequestCount == 0)
        #expect(view.state == TerminalViewState(itemCount: 34, lines: [.prompt(text: "logout"), .unknownCommand(name: "logout")], input: "",
            mole: Mole(action: .error, seq: 1)
        ))
    }

    @Test func 터미널이떠있을때_인자가붙은없는명령을치면_첫낱말을명령이름으로그리는지() async {
        // given
        await attachLoaded()

        // when
        await send(.submitted(text: "찻기 결제"))

        // then
        #expect(view.state?.lines == [.prompt(text: "찻기 결제"), .unknownCommand(name: "찻기", suggestion: "찾기 결제")])
    }

    @Test func 없는명령을한번쳤을때_다시없는명령을치면_앞출력뒤에이어서그리는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "찻기"))

        // when
        await send(.submitted(text: "최긴"))

        // then
        #expect(view.state?.lines == [
            .prompt(text: "찻기"), .unknownCommand(name: "찻기", suggestion: "찾기"),
            .prompt(text: "최긴"), .unknownCommand(name: "최긴", suggestion: "최근"),
        ])
    }

    @Test func 터미널이떠있을때_빈줄에서엔터를치면_아무것도그리지않는지() async {
        // given
        await attachLoaded()
        let rendersBefore = view.states.count

        // when
        await send(.submitted(text: "   "))

        // then
        #expect(view.states.count == rendersBefore)
    }

    // MARK: 담기(#56 계약, ARC-001·ARC-005·COM-001)

    private static let linkItem = ItemSummary(
        number: 30,
        kind: .link,
        title: "카페 텀블러 할인, 올겨울 캠페인 늘었다",
        source: "carti1108.github.io",
        status: .received,
        tags: [],
        savedAt: "2026-11-27T11:00:00+09:00"
    )

    @Test func 터미널이떠있을때_담기와링크를치면_멱등성키를붙여링크저장을요청하는지() async throws {
        // given
        await attachLoaded()

        // when
        await send(.submitted(text: "담기 https://carti1108.github.io/grep-seed-demo/l1.html"))

        // then
        let call = try #require(stubs.saveItem.received.last)
        #expect(call.request == .link(url: "https://carti1108.github.io/grep-seed-demo/l1.html"))
        #expect(UUID(uuidString: call.idempotencyKey) != nil)
    }

    @Test(arguments: ["담기 오늘 회의 메모: 텀블러 캠페인", "keep ftp://example.com/a"])
    func 터미널이떠있을때_담기뒤에링크가아닌글을치면_글저장을요청하는지(line: String) async {
        // given
        await attachLoaded()
        let text = String(line.drop(while: { !$0.isWhitespace }).dropFirst())

        // when
        await send(.submitted(text: line))

        // then
        #expect(stubs.saveItem.received.map(\.request) == [.text(text)])
    }

    @Test func 링크저장을기다릴때_서버가저장됨으로답하면_저장됨줄을그리고자료수를하나늘리는지() async {
        // given
        await attachLoaded()
        let line = "담기 https://carti1108.github.io/grep-seed-demo/l1.html"
        await send(.submitted(text: line))

        // when
        await fixture.respond(\.saveItem, .saved(Self.linkItem))

        // then
        #expect(view.state == TerminalViewState(itemCount: 35, lines: [.prompt(text: line), .saved(item: Self.linkItem)], processingCount: 1,
            mole: Mole(action: .save, seq: 1)
        ))
    }

    @Test func 링크저장을기다릴때_서버가이미있음으로답하면_기존자료를보이고자료수를그대로두는지() async {
        // given
        await attachLoaded()
        let line = "담기 https://carti1108.github.io/grep-seed-demo/l1.html"
        await send(.submitted(text: line))

        // when
        await fixture.respond(\.saveItem, .duplicate(Self.linkItem))

        // then
        #expect(view.state == TerminalViewState(itemCount: 34, lines: [.prompt(text: line), .alreadySaved(item: Self.linkItem)], processingCount: 1))
    }

    @Test func 링크저장을기다릴때_서버가휴지통에있음으로답하면_휴지통줄을그리는지() async {
        // given
        await attachLoaded()
        let line = "담기 https://carti1108.github.io/grep-seed-demo/l1.html"
        await send(.submitted(text: line))

        // when
        await fixture.respond(\.saveItem, .inTrash(Self.linkItem))

        // then
        #expect(view.state == TerminalViewState(itemCount: 34, lines: [.prompt(text: line), .inTrash(number: 30)]))
    }

    @Test(arguments: [SaveFailure.disconnected, .timedOut, .serverError])
    func 링크저장을기다릴때_저장에실패하면_실패줄을그리고친줄을입력줄에남기는지(reason: SaveFailure) async {
        // given
        await attachLoaded()
        let line = "담기 https://carti1108.github.io/grep-seed-demo/l1.html"
        await send(.submitted(text: line))

        // when
        await fixture.respond(\.saveItem, .failed(reason))

        // then
        #expect(view.state == TerminalViewState(
            itemCount: 34, lines: [.prompt(text: line), .saveFailed(reason: reason, recovery: .inputKept)], input: line,
            mole: Mole(action: .error, seq: 1)
        ))
    }

    @Test func 링크저장을기다릴때_서버가세션만료로답하면_친줄과함께만료를알리는지() async {
        // given
        await attachLoaded()
        let line = "담기 https://carti1108.github.io/grep-seed-demo/l1.html"
        await send(.submitted(text: line))

        // when
        await fixture.respond(\.saveItem, .sessionExpired)

        // then
        #expect(listener.expiredInputs == [line])
    }

    @Test func 저장이응답없음으로실패했을때_되살린줄을그대로다시치면_같은멱등성키로요청하는지() async throws {
        // given
        await attachLoaded()
        let line = "담기 오늘 회의 메모"
        await send(.submitted(text: line))
        await fixture.respond(\.saveItem, .failed(.timedOut))
        let firstKey = try #require(stubs.saveItem.received.last?.idempotencyKey)

        // when
        await send(.submitted(text: line))

        // then
        #expect(stubs.saveItem.received.last?.idempotencyKey == firstKey)
    }

    @Test func 저장이끝났을때_같은줄을다시치면_새멱등성키로요청하는지() async throws {
        // given
        await attachLoaded()
        let line = "담기 오늘 회의 메모"
        await send(.submitted(text: line))
        await fixture.respond(\.saveItem, .saved(Self.linkItem))
        let firstKey = try #require(stubs.saveItem.received.last?.idempotencyKey)

        // when
        await send(.submitted(text: line))

        // then
        #expect(stubs.saveItem.received.last?.idempotencyKey != firstKey)
    }

    @Test func 저장을기다리는중에새글을쳤을때_저장이실패하면_친새글을덮어쓰지않는지() async {
        // given
        await attachLoaded()
        await send(.submitted(text: "담기 https://example.com/a"))
        await send(.inputChanged(text: "찾기 텀블러"))

        // when
        await fixture.disconnect(\.saveItem, .failed(.disconnected))

        // then
        #expect(view.state?.input == "찾기 텀블러")
        #expect(view.state?.lines.last == .saveFailed(reason: .disconnected, recovery: .retry(command: "담기 https://example.com/a")))
    }

    @Test func 터미널이떠있을때_담기만치면_요청없이빠진인자줄을그리는지() async {
        // given
        await attachLoaded()
        let requestsBefore = stubs.requestCount

        // when
        await send(.submitted(text: "담기"))

        // then
        #expect(stubs.requestCount == requestsBefore)
        #expect(view.state?.lines == [.prompt(text: "담기"), .missingArgument(command: .keep)])
    }

    // MARK: 붙여 넣기(#57, user-flow 3절 1단계)

    @Test func 터미널이떠있을때_링크를붙여넣으면_명령없이링크저장을요청하고담기줄로찍는지() async {
        // given
        await attachLoaded()
        let link = "https://carti1108.github.io/grep-seed-demo/l1.html"

        // when
        await send(.pasted(text: link))

        // then
        #expect(stubs.saveItem.received.map(\.request) == [.link(url: link)])
        #expect(view.state?.lines == [.prompt(text: "담기 \(link)")])
    }

    @Test func 터미널이떠있을때_여러줄글을붙여넣으면_줄바꿈을살려글저장을요청하는지() async {
        // given
        await attachLoaded()
        let memo = "텀블러 세척 메모\n베이킹소다 한 숟갈"

        // when
        await send(.pasted(text: "  \(memo)\n"))

        // then
        #expect(stubs.saveItem.received.map(\.request) == [.text(memo)])
    }

    @Test func 붙여넣은링크저장이실패했을때_입력줄을보면_담기와그링크가남아있는지() async {
        // given
        await attachLoaded()
        let link = "https://example.com/a"
        await send(.pasted(text: link))

        // when
        await fixture.respond(\.saveItem, .failed(.timedOut))

        // then
        #expect(view.state?.input == "담기 \(link)")
        #expect(view.state?.lines.last == .saveFailed(reason: .timedOut, recovery: .inputKept))
    }

    @Test func 터미널이떠있을때_빈글을붙여넣으면_요청하지않는지() async {
        // given
        await attachLoaded()
        let requestsBefore = stubs.requestCount

        // when
        await send(.pasted(text: " \n "))

        // then
        #expect(stubs.requestCount == requestsBefore)
    }

    // MARK: 끌어다 놓기(#57, COM-004 규칙 3·8)

    private static let pdf = DroppedFile(id: "f1", name: "겨울 굿즈 예산안.pdf", size: 120_000)
    private static let fileItem = ItemSummary(
        number: 35, kind: .file, title: "겨울 굿즈 예산안.pdf", source: "pdf", status: .received, tags: [],
        savedAt: "2026-11-27T11:00:00+09:00"
    )

    @Test func 파일하나를놓았을때_저장되면_저장됨줄을그리고파일을놓는지() async {
        // given
        await attachLoaded()

        // when
        await send(.filesDropped(files: [Self.pdf]))
        await fixture.respond(\.saveDroppedFiles.each, .saved(Self.fileItem))

        // then
        #expect(stubs.saveDroppedFiles.received == [[Self.pdf]])
        #expect(view.state?.lines == [.prompt(text: "담기 겨울 굿즈 예산안.pdf"), .saved(item: Self.fileItem)])
        #expect(view.state?.itemCount == 35)
        #expect(stubs.releaseDroppedFiles.releasedIDs == ["f1"])
    }

    @Test func 글을담았을때_서버가2MB를넘었다고하면_글크기와상한을넣어실패로알리는지() async {
        // given: COM-005 값. 글 본문 2MB까지
        await attachLoaded()

        // when
        await send(.submitted(text: "담기 아주 긴 글"))
        let reason = SaveFailure.textTooLarge(bytes: 2_200_000, limitMegabytes: 2)
        await fixture.respond(\.saveItem, .failed(reason))

        // then
        #expect(view.state?.lines.last == .saveFailed(reason: reason, recovery: .inputKept))
    }

    @Test func 두파일을놓았을때_첫파일이20MB를넘으면_그파일만실패로알리고둘째는저장하는지() async {
        // given
        await attachLoaded()
        let big = DroppedFile(id: "f0", name: "영상.mov", size: 30_000_000)

        // when
        await send(.filesDropped(files: [big, Self.pdf]))
        await fixture.respond(\.saveDroppedFiles.each, .failed(.tooLarge(fileName: "영상.mov", bytes: 30_000_000)))
        await fixture.respond(\.saveDroppedFiles.each, .saved(Self.fileItem))

        // then
        #expect(view.state?.lines == [
            .prompt(text: "담기 영상.mov 겨울 굿즈 예산안.pdf"),
            .saveFailed(reason: .tooLarge(fileName: "영상.mov", bytes: 30_000_000), recovery: .file(name: "영상.mov")),
            .saved(item: Self.fileItem),
        ])
        #expect(stubs.releaseDroppedFiles.releasedIDs == ["f0", "f1"])
    }

    @Test func 파일을놓았을때_서버가받지않는형식이라하면_확장자를넣어실패로알리는지() async {
        // given
        await attachLoaded()
        let zip = DroppedFile(id: "z", name: "자료.pdf", size: 10)
        await send(.filesDropped(files: [zip]))

        // when
        await fixture.respond(\.saveDroppedFiles.each, .failed(.unsupportedFormat(fileExtension: "zip")))

        // then
        #expect(view.state?.lines.last == .saveFailed(reason: .unsupportedFormat(fileExtension: "zip"), recovery: .file(name: "자료.pdf")))
    }

    @Test func 파일을놓았을때_올리기가연결끊김이면_실패로알리고파일을놓는지() async {
        // given
        await attachLoaded()
        await send(.filesDropped(files: [Self.pdf]))

        // when
        await fixture.respond(\.saveDroppedFiles.each, .failed(.disconnected))

        // then
        #expect(view.state?.lines.last == .saveFailed(reason: .disconnected, recovery: .file(name: "겨울 굿즈 예산안.pdf")))
        #expect(stubs.releaseDroppedFiles.releasedIDs == ["f1"])
    }
}
