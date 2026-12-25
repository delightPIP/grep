import Foundation
import ItemDomain
import Testing
@testable import GrepPlatform

/// 공유 확장이 받은 것을 대기열에 넣고 바로 비워 보는 흐름(#216). 저장은 #204 대기열로만 한다.
@MainActor
struct ShareExtensionFlowTests {
    private let queue = FileShareQueue(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))

    /// 공유 확장이 복사해 둔 첨부 파일처럼 임시 파일을 만든다.
    private func staged(_ bytes: [UInt8]) -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("staged-\(UUID().uuidString)")
        try? Data(bytes).write(to: url)
        return url
    }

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
        let outcome = await makeFlow(saver: saver).run([.text("메모"), .file(staged([1, 2]), fileName: "a.pdf")])

        // then
        #expect(outcome == .queued(count: 2))
        #expect(queue.pending().count == 2)
    }

    @Test func 서버가거절할때_공유하면_거절로끝나는지() async {
        // given
        let saver = SaverStub(result: .rejected)

        // when
        let outcome = await makeFlow(saver: saver).run([.file(staged([1]), fileName: "a.exe")])

        // then
        #expect(outcome == .rejected)
    }

    @Test(arguments: [
        [SaveFailure.unsupportedFormat(fileExtension: "zip")],
        [.tooLarge(fileName: "a.pdf", bytes: 25_165_824), .unsupportedFormat(fileExtension: "gif")],
    ])
    func 서버가이유를밝혀모두거절할때_공유하면_받은순서대로이유를담아끝나는지(reasons: [SaveFailure]) async {
        // given
        let saver = RejectingSaverStub(reasons: reasons)
        let flow = ShareExtensionFlow(queue: queue, hasSession: { true }, saver: saver, detail: { _ in nil })

        // when
        let outcome = await flow.run(reasons.map { _ in .text("메모") })

        // then
        #expect(outcome == .rejectedBecause(reasons))
        #expect(queue.pending().isEmpty)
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

    @Test func 여러건중뒤의것을넣지못할때_공유하면_앞서넣은칸도빼고읽지못함인지() async {
        // given
        let saver = SaverStub(result: .done)

        // when
        let file = staged([1])
        let outcome = await makeFlow(saver: saver).run([.text("메모"), .file(file, fileName: "없는폴더/a.pdf")])

        // then
        #expect(outcome == .unreadable)
        #expect(queue.pending().isEmpty)
        #expect(saver.saved.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }

    @Test func 갱신토큰이거절됐을때_공유하면_대기열에남기지않고로그인필요인지() async {
        // given
        let saver = SaverStub(result: .sessionExpired)

        // when
        let outcome = await makeFlow(saver: saver).run([.link(URL(string: "https://example.com/a")!)])

        // then
        #expect(outcome == .loginRequired)
        #expect(queue.pending().isEmpty)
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

/// 받은 순서대로 정해 둔 이유를 대며 모두 거절하는 저장 대역.
@MainActor
private final class RejectingSaverStub: ShareSaving {
    private var remaining: [SaveFailure]
    private var reasons: [UUID: SaveFailure] = [:]

    init(reasons: [SaveFailure]) {
        remaining = reasons
    }

    func save(_ entry: ShareQueueEntry) async -> ShareSaveResult {
        reasons[entry.id] = remaining.removeFirst()
        return .rejected
    }

    func failureReason(for id: UUID) -> SaveFailure? {
        reasons[id]
    }
}
