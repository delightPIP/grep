import Foundation
@testable import GrepPlatform
import Testing

/// 공유 확장이 받은 것을 대기열에 넣고 바로 비워 보는 흐름(#216). 저장은 #204 대기열로만 한다.
@MainActor
struct ShareExtensionFlowTests {
    private let queue = FileShareQueue(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))

    private func makeFlow(hasSession: Bool = true, saver: SaverStub) -> ShareExtensionFlow {
        ShareExtensionFlow(queue: queue, hasSession: { hasSession }, saver: saver, detail: { saver.details[$0] })
    }

    @Test func 로그인하지않았을때_공유하면_대기열에넣지않고로그인필요인지() async {
        // given
        let saver = SaverStub(result: .done)

        // when
        let outcome = await makeFlow(hasSession: false, saver: saver).run([.link(URL(string: "https://example.com/a")!)])

        // then
        #expect(outcome == .loginRequired)
        #expect(queue.pending().isEmpty)
        #expect(saver.saved.isEmpty)
    }

    @Test func 서버가저장할때_공유하면_서버가돌려준자료로끝나는지() async {
        // given
        let saver = SaverStub(result: .done, detail: .saved(number: 7, title: "제목", source: "example.com"))

        // when
        let outcome = await makeFlow(saver: saver).run([.link(URL(string: "https://example.com/a")!)])

        // then
        #expect(outcome == .done([.saved(number: 7, title: "제목", source: "example.com")]))
        #expect(saver.saved.map(\.payload) == [.link(url: "https://example.com/a")])
        #expect(queue.pending().isEmpty)
    }

    @Test func 여러건중일부가거절될때_공유하면_받은순서대로거절칸을비워끝나는지() async {
        // given
        let saver = LinkOnlySaverStub(detail: .saved(number: 9, title: "링크", source: nil))
        let flow = ShareExtensionFlow(queue: queue, hasSession: { true }, saver: saver, detail: { saver.details[$0] })

        // when
        let outcome = await flow.run([.text("메모"), .link(URL(string: "https://example.com/a")!)])

        // then
        #expect(outcome == .done([nil, .saved(number: 9, title: "링크", source: nil)]))
        #expect(queue.pending().isEmpty)
    }

    @Test func 연결이없을때_공유하면_대기열에남기고대기건수를알리는지() async {
        // given
        let saver = SaverStub(result: .retryLater)

        // when
        let outcome = await makeFlow(saver: saver).run([.text("메모"), .file(Data([1, 2]), fileName: "a.pdf")])

        // then
        #expect(outcome == .queued(count: 2))
        #expect(queue.pending().count == 2)
    }

    @Test func 서버가거절할때_공유하면_거절로끝나는지() async {
        // given
        let saver = SaverStub(result: .rejected)

        // when
        let outcome = await makeFlow(saver: saver).run([.file(Data([1]), fileName: "a.exe")])

        // then
        #expect(outcome == .rejected)
    }

    @Test func 올리기가오래걸릴때_공유하면_기다리지않고대기건수로끝내는지() async {
        // given
        let saver = SaverStub(result: .done, delay: .seconds(10))
        let flow = ShareExtensionFlow(queue: queue, hasSession: { true }, saver: saver, detail: { saver.details[$0] }, waitLimit: .milliseconds(50))

        // when
        let outcome = await flow.run([.link(URL(string: "https://example.com/a")!)])

        // then
        #expect(outcome == .queued(count: 1))
    }

    @Test func 연결이없을때_공유하면_대기열칸에공유한계정을적는지() async {
        // given
        let saver = SaverStub(result: .retryLater)
        let flow = ShareExtensionFlow(queue: queue, hasSession: { true }, ownerSubject: "user-a", saver: saver, detail: { saver.details[$0] })

        // when
        _ = await flow.run([.text("메모")])

        // then
        #expect(queue.pending().map(\.ownerSubject) == ["user-a"])
    }

    @Test func 받은것이없을때_공유하면_읽지못함인지() async {
        // given
        let saver = SaverStub(result: .done)

        // when
        let outcome = await makeFlow(saver: saver).run([])

        // then
        #expect(outcome == .unreadable)
    }
}

@MainActor
private final class SaverStub: ShareSaving {
    private let result: ShareSaveResult
    private let detail: ShareSavedItem?
    private let delay: Duration?
    private(set) var saved: [ShareQueueEntry] = []
    private(set) var details: [UUID: ShareSavedItem] = [:]

    init(result: ShareSaveResult, detail: ShareSavedItem? = nil, delay: Duration? = nil) {
        self.result = result
        self.detail = detail
        self.delay = delay
    }

    func save(_ entry: ShareQueueEntry) async -> ShareSaveResult {
        saved.append(entry)
        if let delay { try? await Task.sleep(for: delay) }
        if let detail { details[entry.id] = detail }
        return result
    }
}

/// 링크만 저장하고 나머지는 거절하는 저장 대역.
@MainActor
private final class LinkOnlySaverStub: ShareSaving {
    private let detail: ShareSavedItem
    private(set) var details: [UUID: ShareSavedItem] = [:]

    init(detail: ShareSavedItem) {
        self.detail = detail
    }

    func save(_ entry: ShareQueueEntry) async -> ShareSaveResult {
        guard case .link = entry.payload else { return .rejected }
        details[entry.id] = detail
        return .done
    }
}
