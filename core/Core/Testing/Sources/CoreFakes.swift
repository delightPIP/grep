#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
import AuthDomain
import AuthInfrastructure
import ClipboardInfrastructure
import FileInfrastructure
import HistoryInfrastructure
import ItemDomain
import ItemInfrastructure
import NetworkInfrastructure
import RIBs
import TimeInfrastructure

/// 메인 액터에 쌓인 Task가 다음 대기 지점까지 돌도록 양보한다.
@MainActor
public func runCurrent() async {
    for _ in 0..<50 { await Task.yield() }
}

/// `sub`만 든 JWT 모양의 접근 토큰. 서명은 가짜다(코어는 서명을 보지 않는다).
public func fakeAccessToken(subject: String) -> String {
    let json = #"{"sub":"\#(subject)"}"#
    let payload = Data(json.utf8).base64EncodedString()
        .replacing("+", with: "-")
        .replacing("/", with: "_")
        .replacing("=", with: "")
    return "eyJhbGciOiJFUzI1NiJ9.\(payload).c2ln"
}

/// 로그인 창이 닫히는 시점과 결과를 테스트가 정하는 인증 서비스.
@MainActor
public final class FakeAuthService: AuthService {
    public private(set) var signInRequests: [AuthProvider] = []
    public private(set) var signOutCount = 0
    public private(set) var clearExpiredSessionCount = 0
    /// `accessToken()`이 돌려줄 값. nil이면 세션이 없거나 갱신에 실패한 것이다.
    public var token: String?
    /// 주면 로그아웃이 이 오류로 실패하고 세션이 남는다.
    public var signOutError: AuthServiceError?
    private var pending: CheckedContinuation<SignInResult, Never>?

    public init(token: String? = nil) {
        self.token = token
    }

    public func signIn(_ provider: AuthProvider) async throws(AuthServiceError) -> SignInResult {
        signInRequests.append(provider)
        return await withTaskCancellationHandler {
            await withCheckedContinuation { pending = $0 }
        } onCancel: {
            Task { @MainActor in self.respond(.cancelled) }
        }
    }

    /// 열려 있는 로그인 창을 `result`로 끝낸다. 성공이면 토큰이 생긴다.
    public func respond(_ result: SignInResult, token: String = fakeAccessToken(subject: "user-a")) {
        guard let continuation = pending else { return }
        pending = nil
        if result == .success { self.token = token }
        continuation.resume(returning: result)
    }

    public func signOut() async throws(AuthServiceError) {
        if let signOutError { throw signOutError }
        signOutCount += 1
        token = nil
    }

    public func clearExpiredSession() async throws(AuthServiceError) {
        clearExpiredSessionCount += 1
        token = nil
    }

    public func accessToken() async throws(AuthServiceError) -> String? { token }
}

/// 응답 시점과 내용을 테스트가 정하는 전송 계층. 기다리는 요청이 여럿이면 먼저 온 요청부터 응답한다.
@MainActor
public final class FakeHTTPTransport: HTTPTransport {
    public private(set) var requests: [HTTPRequest] = []
    private var pending: [CheckedContinuation<Result<HTTPResponse, HTTPTransportError>, Never>] = []

    public init() {}

    public func send(_ request: HTTPRequest) async throws(HTTPTransportError) -> HTTPResponse {
        requests.append(request)
        let result = await withTaskCancellationHandler {
            await withCheckedContinuation { pending.append($0) }
        } onCancel: {
            Task { @MainActor in self.respond(.failure(.cancelled)) }
        }
        return try result.get()
    }

    /// 가장 먼저 기다리기 시작한 요청에 응답한다. 기다리는 요청이 없으면 아무것도 하지 않는다.
    public func respond(_ result: Result<HTTPResponse, HTTPTransportError>) {
        guard !pending.isEmpty else { return }
        pending.removeFirst().resume(returning: result)
    }

    public func respond(status: Int = 200, json: String) {
        respond(.success(HTTPResponse(status: status, body: Array(json.utf8))))
    }

    /// 가장 늦게 기다리기 시작한 요청에 먼저 응답한다. 응답 순서가 뒤바뀌는 경우를 만든다.
    public func respondToLatest(status: Int = 200, json: String) {
        guard !pending.isEmpty else { return }
        pending.removeLast().resume(returning: .success(HTTPResponse(status: status, body: Array(json.utf8))))
    }
}

/// 피처를 단독으로 테스트할 때 부모 역할을 하는 Router. 자식을 붙이면 활성화되고, 떼면 비활성화된다.
@MainActor
public final class TestParentRouter {
    public let router = Router(interactor: Interactor())

    public init() {
        router.load()
        router.interactable.activate()
    }

    public func attach(_ child: any Routing) { router.attachChild(child) }

    public func detach(_ child: any Routing) { router.detachChild(child) }
}

/// 자식 Buildable 가짜가 돌려주는 빈 Router. 뷰만 가진다.
public typealias StubRouter<View> = ViewableRouter<Interactor, View>

/// 복사 결과를 테스트가 정하는 클립보드.
@MainActor
public final class FakeClipboard: ClipboardPort {
    public private(set) var copied: [String] = []
    /// 있으면 이 오류로 넣지 못한다.
    public var failure: ClipboardError?

    public init() {}

    public func copy(_ text: String) async throws(ClipboardError) {
        copied.append(text)
        if let failure { throw failure }
    }
}

/// 올린 파일을 모으는 파일 포트. `failure`가 있으면 그 오류로 실패한다.
@MainActor
public final class FakeFilePort: FilePort {
    public private(set) var uploads: [(fileID: String, uploadURL: String)] = []
    public private(set) var released: [String] = []
    public var failure: FileUploadError?
    /// `readText`가 돌려줄 글. 없는 이름표면 `missingFile`.
    public var texts: [String: String] = [:]

    public init() {}

    public func readText(_ fileID: String) async throws(FileUploadError) -> String {
        guard let text = texts[fileID] else { throw .missingFile }
        return text
    }

    public func upload(_ fileID: String, to uploadURL: String) async throws(FileUploadError) {
        uploads.append((fileID, uploadURL))
        if let failure { throw failure }
    }

    public func release(_ fileID: String) async throws(FileUploadError) { released.append(fileID) }
}

/// 메모리에만 남기는 기록 저장소.
@MainActor
public final class FakeHistoryStore: HistoryStore {
    public var record: HistoryRecord?
    /// 켜면 `load()`가 `releaseLoad()`까지 기다린다. 되살리는 중에 끼어드는 입력·응답을 만든다.
    public var holdsLoad = false
    private var heldLoads: [CheckedContinuation<Void, Never>] = []

    public init(record: HistoryRecord? = nil) {
        self.record = record
    }

    public func load() async throws(HistoryStoreError) -> HistoryRecord? {
        // 실제 저장소처럼 부른 때의 기록을 읽는다. 기다리는 동안 쓴 기록은 섞지 않는다.
        let loaded = record
        if holdsLoad { await withCheckedContinuation { heldLoads.append($0) } }
        return loaded
    }

    /// 기다리던 `load()`를 놓는다.
    public func releaseLoad() {
        holdsLoad = false
        let held = heldLoads
        heldLoads = []
        held.forEach { $0.resume() }
    }

    public func save(_ record: HistoryRecord) async throws(HistoryStoreError) { self.record = record }

    public func clear() async throws(HistoryStoreError) { record = nil }
}

/// 테스트가 시간을 앞당기는 `Sleeper`. `advance(by:)`로 지난 만큼만 깨운다.
@MainActor
public final class FakeSleeper: Sleeper {
    private struct Waiter {
        let id: Int
        let deadline: Duration
        let continuation: CheckedContinuation<Void, Never>
    }

    private var now: Duration = .zero
    private var nextID = 0
    private var waiters: [Waiter] = []

    public init() {}

    public func sleep(for duration: Duration) async {
        let id = nextID
        nextID += 1
        let deadline = now + duration
        await withTaskCancellationHandler {
            await withCheckedContinuation { waiters.append(Waiter(id: id, deadline: deadline, continuation: $0)) }
        } onCancel: {
            Task { @MainActor in self.wake { $0.id == id } }
        }
    }

    /// 시간을 `duration`만큼 앞당기고, 깨어난 Task가 다음 대기 지점까지 돌게 한다.
    public func advance(by duration: Duration) async {
        now += duration
        wake { $0.deadline <= self.now }
        await runCurrent()
    }

    private func wake(where isDue: (Waiter) -> Bool) {
        let due = waiters.filter(isDue)
        waiters.removeAll(where: isDue)
        due.forEach { $0.continuation.resume() }
    }
}

/// 공유 실패를 미리 쌓아 둔 받은 편지함. `take()`하면 빈다.
@MainActor
public final class FakeShareFailureInbox: ShareFailureInbox {
    private var notices: [ShareFailureNotice]

    public init(notices: [ShareFailureNotice] = []) {
        self.notices = notices
    }

    /// 아직 꺼내지 않은 알림.
    public var remaining: [ShareFailureNotice] { notices }

    public func take() -> [ShareFailureNotice] {
        defer { notices = [] }
        return notices
    }
}
