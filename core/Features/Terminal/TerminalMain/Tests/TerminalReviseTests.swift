import FeatureTerminal
import FeatureTerminalInterface
import ItemDomain
import ItemTesting
import TerminalDomain
import Testing

@MainActor
struct TerminalReviseTests {
    @Test func 고치기번호를칠때_편집을열고제출하면_고치기를요청하고고침줄을찍는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach(itemCount: 5)
        let original = TerminalFixture.item(5, summary: "원래 요약")
        let updated = ItemSummary(
            number: 5, kind: .link, title: "새 제목", source: "example.com", status: .ready,
            listSummary: "직접 쓴 요약", summarySource: .user, tags: [], savedAt: "2026-11-27T10:00:00+09:00"
        )

        // when
        await fixture.submit("고치기 5")
        await fixture.respond(\.fetchItemStatuses, .found(items: [original], missing: []))
        let opened = fixture.state.revising
        await fixture.send(.reviseSubmitted(number: 5, title: "새 제목", summary: "직접 쓴 요약"))
        await fixture.respond(\.reviseItem, .revised(updated))

        // then
        #expect(opened == Revising(number: 5, title: "자료 5", summary: "원래 요약"))
        #expect(fixture.state.revising == nil)
        #expect(fixture.stubs.reviseItem.received == [
            ReviseItemCall(number: 5, title: "새 제목", summary: "직접 쓴 요약", removeTags: nil),
        ])
        #expect(fixture.state.lines.contains(.revised(item: updated)))
    }

    @Test func 고치기편집중일때_제목만바꿔제출하면_요약은보내지않는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach(itemCount: 5)
        await fixture.submit("고치기 5")
        await fixture.respond(\.fetchItemStatuses, .found(items: [TerminalFixture.item(5, summary: "원래 요약")], missing: []))

        // when
        await fixture.send(.reviseSubmitted(number: 5, title: "새 제목", summary: "원래 요약"))

        // then
        #expect(fixture.stubs.reviseItem.received == [
            ReviseItemCall(number: 5, title: "새 제목", summary: nil, removeTags: nil),
        ])
    }

    @Test func 고치기편집중일때_요약만바꿔제출하면_제목은보내지않는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach(itemCount: 5)
        await fixture.submit("고치기 5")
        await fixture.respond(\.fetchItemStatuses, .found(items: [TerminalFixture.item(5, summary: "원래 요약")], missing: []))

        // when
        await fixture.send(.reviseSubmitted(number: 5, title: "자료 5", summary: "직접 쓴 요약"))

        // then
        #expect(fixture.stubs.reviseItem.received == [
            ReviseItemCall(number: 5, title: nil, summary: "직접 쓴 요약", removeTags: nil),
        ])
    }

    @Test func 고치기편집중일때_아무칸도안바꾸고제출하면_요청없이취소됨을찍는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach(itemCount: 5)
        await fixture.submit("고치기 5")
        await fixture.respond(\.fetchItemStatuses, .found(items: [TerminalFixture.item(5, summary: "원래 요약")], missing: []))
        let requestsBefore = fixture.stubs.requestCount

        // when
        await fixture.send(.reviseSubmitted(number: 5, title: "자료 5", summary: "원래 요약"))

        // then
        #expect(fixture.stubs.requestCount == requestsBefore)
        #expect(fixture.state.revising == nil)
        #expect(fixture.state.lines.contains(.cancelled))
    }

    @Test func 고치기편집중일때_취소하면_편집상태를닫고취소됨을찍는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach(itemCount: 5)
        await fixture.submit("고치기 5")
        await fixture.respond(\.fetchItemStatuses, .found(items: [TerminalFixture.item(5)], missing: []))

        // when
        await fixture.send(.reviseCancelled)

        // then
        #expect(fixture.state.revising == nil)
        #expect(fixture.state.lines.contains(.cancelled))
    }

    @Test func 태그지우기명령을칠때_고치기가성공하면_태그지움줄을찍는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach(itemCount: 5)
        let updated = TerminalFixture.item(5)

        // when
        await fixture.submit("고치기 5 -#광고 -#스팸")
        await fixture.respond(\.fetchItemStatuses, .found(items: [TerminalFixture.item(5, tags: ["광고", "스팸"])], missing: []))
        await fixture.respond(\.reviseItem, .revised(updated))

        // then
        #expect(fixture.stubs.reviseItem.received == [
            ReviseItemCall(number: 5, title: nil, summary: nil, removeTags: ["광고", "스팸"]),
        ])
        #expect(fixture.state.lines.contains(.tagsRemoved(item: updated, tags: ["광고", "스팸"])))
    }

    @Test func 자료에없는태그를지우라고쳤을때_번호를확인하면_고치기요청없이없는태그줄을찍는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach(itemCount: 5)
        await fixture.submit("고치기 5 -#없음")

        // when
        await fixture.respond(\.fetchItemStatuses, .found(items: [TerminalFixture.item(5, tags: ["광고"])], missing: []))

        // then
        #expect(fixture.stubs.reviseItem.received.isEmpty)
        #expect(fixture.state.lines.last == .tagsNotFound(number: 5, tags: ["없음"]))
    }

    @Test func 고른파일자료를고칠때_제목을바꾸면_선택에종류와출처를그대로두는지() async {
        // given
        let fixture = TerminalFixture()
        await fixture.attach(itemCount: 5)
        let file = ItemSummary(
            number: 5, kind: .file, title: "명세.pdf", source: "pdf", status: .ready, tags: [],
            savedAt: "2026-11-27T10:00:00+09:00"
        )
        let updated = ItemSummary(
            number: 5, kind: .file, title: "새 명세.pdf", source: "pdf", status: .ready, tags: [],
            savedAt: "2026-11-27T10:00:00+09:00"
        )
        await fixture.submit("고르기 5")
        await fixture.respond(\.fetchItemStatuses, .found(items: [file], missing: []))
        await fixture.submit("고치기 5")
        await fixture.respond(\.fetchItemStatuses, .found(items: [file], missing: []))

        // when
        await fixture.send(.reviseSubmitted(number: 5, title: "새 명세.pdf", summary: ""))
        await fixture.respond(\.reviseItem, .revised(updated))

        // then
        #expect(fixture.state.selection == [ItemRef(number: 5, title: "새 명세.pdf", kind: .file, source: "pdf")])
    }
}
