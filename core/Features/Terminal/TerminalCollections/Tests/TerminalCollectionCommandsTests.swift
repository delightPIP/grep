import BundleDomain
import BundleTesting
import FeatureTerminalTesting
import ItemDomain
import ItemTesting
import TerminalCommandKitTesting
import Testing
import TimeTesting

@testable import TerminalCollections

/// 묶음·휴지통·고치기 모듈만 붙여 본다(ARC-008, COM-007).
@MainActor
struct TerminalCollectionCommandsTests {
    private let context = FakeTerminalContext()
    private let stubs = TerminalUseCaseStubs()

    private static func item(_ number: Int, tags: [String]) -> ItemSummary {
        ItemSummary(
            number: number, kind: .link, title: "자료 \(number)", source: "example.com", status: .ready,
            tags: tags, savedAt: "2026-11-27T10:00:00+09:00"
        )
    }

    @Test func 한건을버릴때_옮겨지면_자료가바뀌었다고알리는지() async {
        // given
        let commands = TerminalCollectionCommands(context: context, useCases: stubs.useCases.collections)
        stubs.trashItems.outcome = .moved([ItemRef(number: 5, title: "자료 5")])

        // when
        commands.dropItems("5", typed: "버리기 5")
        await runCurrent()

        // then
        #expect(stubs.trashItems.received == [[5]])
        #expect(context.itemsChangedCount == 1)
        #expect(context.viewState.lines.contains(.dropped(items: [ItemRef(number: 5, title: "자료 5")])))
    }

    @Test func 여러건을버릴때_묻고_다른글로답하면_보내지않는지() async {
        // given
        let commands = TerminalCollectionCommands(context: context, useCases: stubs.useCases.collections)
        commands.dropItems("5 6", typed: "버리기 5 6")

        // when
        let answered = commands.answer("최근")
        commands.cancelPendingAnswer()
        await runCurrent()

        // then
        #expect(!answered)
        #expect(context.viewState.lines.last == .dropConfirm(total: 2))
        #expect(stubs.trashItems.received.isEmpty)
        #expect(!commands.hasPendingAnswer)
    }

    @Test func 태그빼기로고칠때_없는번호면_빼려던태그만보내고없는번호줄을찍는지() async {
        // given
        let commands = TerminalCollectionCommands(context: context, useCases: stubs.useCases.collections)
        stubs.fetchItemStatuses.outcome = .found(items: [Self.item(3, tags: ["읽을거리"])], missing: [])
        stubs.reviseItem.outcome = .notFound

        // when
        commands.reviseItem("3 -#읽을거리", typed: "고치기 3 -#읽을거리")
        await runCurrent()

        // then
        #expect(stubs.reviseItem.received == [.init(number: 3, title: nil, summary: nil, removeTags: ["읽을거리"])])
        #expect(context.viewState.lines.last == .notFound(numbers: [3]))
    }

    // MARK: 없는 태그 지우기(#489, commands 6절)

    @Test func 자료에없는태그일때_지우라고하면_보내지않고없는태그줄만찍는지() async {
        // given
        let commands = TerminalCollectionCommands(context: context, useCases: stubs.useCases.collections)
        stubs.fetchItemStatuses.outcome = .found(items: [Self.item(3, tags: ["읽을거리"])], missing: [])

        // when
        commands.reviseItem("3 -#광고 -#스팸", typed: "고치기 3 -#광고 -#스팸")
        await runCurrent()

        // then
        #expect(stubs.fetchItemStatuses.received == [[3]])
        #expect(stubs.reviseItem.received.isEmpty)
        #expect(context.itemsChangedCount == 0)
        #expect(context.viewState.lines == [
            .prompt(text: "고치기 3 -#광고 -#스팸"), .tagsNotFound(number: 3, tags: ["광고", "스팸"]),
        ])
    }

    @Test func 있는태그와없는태그를함께쳤을때_지우면_있는것만보내고없는태그줄을이어찍는지() async {
        // given
        let commands = TerminalCollectionCommands(context: context, useCases: stubs.useCases.collections)
        let revised = Self.item(3, tags: [])
        stubs.fetchItemStatuses.outcome = .found(items: [Self.item(3, tags: ["읽을거리"])], missing: [])
        stubs.reviseItem.outcome = .revised(revised)

        // when
        commands.reviseItem("3 -#광고 -#읽을거리", typed: "고치기 3 -#광고 -#읽을거리")
        await runCurrent()

        // then
        #expect(stubs.reviseItem.received == [.init(number: 3, title: nil, summary: nil, removeTags: ["읽을거리"])])
        #expect(context.viewState.lines.suffix(2) == [
            .tagsRemoved(item: revised, tags: ["읽을거리"]), .tagsNotFound(number: 3, tags: ["광고"]),
        ])
        #expect(context.itemsChangedCount == 1)
    }

    @Test func 태그가영문소문자일때_대문자로지우면_같은태그로보고보내는지() async {
        // given: 서버도 대소문자를 가리지 않고 지운다(ARC-002 규칙 5)
        let commands = TerminalCollectionCommands(context: context, useCases: stubs.useCases.collections)
        let revised = Self.item(3, tags: [])
        stubs.fetchItemStatuses.outcome = .found(items: [Self.item(3, tags: ["swift"])], missing: [])
        stubs.reviseItem.outcome = .revised(revised)

        // when
        commands.reviseItem("3 -#Swift", typed: "고치기 3 -#Swift")
        await runCurrent()

        // then
        #expect(stubs.reviseItem.received.map(\.removeTags) == [["Swift"]])
        #expect(context.viewState.lines.last == .tagsRemoved(item: revised, tags: ["Swift"]))
    }

    @Test func 태그를지울번호가없을때_확인하면_보내지않고없는번호줄을찍는지() async {
        // given
        let commands = TerminalCollectionCommands(context: context, useCases: stubs.useCases.collections)
        stubs.fetchItemStatuses.outcome = .found(items: [], missing: [3])

        // when
        commands.reviseItem("3 -#광고", typed: "고치기 3 -#광고")
        await runCurrent()

        // then
        #expect(stubs.reviseItem.received.isEmpty)
        #expect(context.viewState.lines.last == .notFound(numbers: [3]))
    }

    @Test func 태그를지우려고번호를확인할때_서버에닿지못하면_다시에친명령을두는지() async {
        // given
        let commands = TerminalCollectionCommands(context: context, useCases: stubs.useCases.collections)
        stubs.fetchItemStatuses.outcome = .failed(.disconnected)

        // when
        commands.reviseItem("3 -#광고", typed: "고치기 3 -#광고")
        await runCurrent()

        // then
        #expect(stubs.reviseItem.received.isEmpty)
        #expect(context.viewState.lines.last == .commandFailed(command: .revise, reason: .disconnected, retry: "고치기 3 -#광고"))
    }

    @Test func 여러건버리기를확인했는데_서버에닿지못하면_다시에처음친명령을두는지() async {
        // given
        let commands = TerminalCollectionCommands(context: context, useCases: stubs.useCases.collections)
        stubs.trashItems.outcome = .failed(.disconnected)
        commands.dropItems("5 6", typed: "버리기 5 6")

        // when
        _ = commands.answer("버리기")
        await runCurrent()

        // then: COM-010 규칙 1 `→ 다시: <친 명령>`. `버리기`만 다시 치면 번호가 없다.
        #expect(context.viewState.lines.last == .commandFailed(command: .drop, reason: .disconnected, retry: "버리기 5 6"))
    }

    @Test func 휴지통비우기를확인했는데_서버에닿지못하면_다시에처음친명령을두는지() async {
        // given
        let commands = TerminalCollectionCommands(context: context, useCases: stubs.useCases.collections)
        stubs.fetchTrash.outcome = .page(total: 3, items: [], nextCursor: nil)
        stubs.emptyTrash.outcome = .failed(.timedOut)
        commands.handleBin("비우기", typed: "휴지통 비우기")
        await runCurrent()

        // when
        _ = commands.answer("비우기")
        await runCurrent()

        // then
        #expect(context.viewState.lines.last == .commandFailed(command: .bin, reason: .timedOut, retry: "휴지통 비우기"))
    }

    @Test func 묶음지우기를확인했는데_서버에닿지못하면_다시에처음친명령을두는지() async {
        // given
        let commands = TerminalCollectionCommands(context: context, useCases: stubs.useCases.collections)
        stubs.fetchBundlePage.outcome = .success(BundlePage(name: "pay", total: 2, items: [], nextCursor: nil))
        stubs.deleteBundle.outcome = .failed(.serverError)
        commands.handleBundle("pay 지우기", typed: "묶음 pay 지우기")
        await runCurrent()

        // when
        _ = commands.answer("지우기")
        await runCurrent()

        // then
        #expect(context.viewState.lines.last == .commandFailed(command: .pack, reason: .serverError, retry: "묶음 pay 지우기"))
    }

    @Test func 고른자료를묶음에넣는동안_새로고르면_응답때보낸자료만선택에서빼는지() async {
        // given: 1·2를 골라 `묶음 pay`를 보냈다
        let one = ItemRef(number: 1, title: "자료 1")
        let two = ItemRef(number: 2, title: "자료 2")
        let seven = ItemRef(number: 7, title: "자료 7")
        context.update(context.viewState.with(selection: [one, two]))
        let commands = TerminalCollectionCommands(context: context, useCases: stubs.useCases.collections)
        stubs.addItemsToBundle.outcome = .success(BundleAdded(name: "pay", count: 2, alreadyCount: 0))
        commands.handleBundle("pay", typed: "묶음 pay")

        // when: 응답 전에 7을 골랐다
        context.update(context.viewState.with(selection: [one, two, seven]))
        await runCurrent()

        // then: 묶음에 넣지 않은 7은 선택에 남는다(`버리기`와 같다)
        #expect(stubs.addItemsToBundle.received.map(\.numbers) == [[1, 2]])
        #expect(context.viewState.selection == [seven])
    }
}
