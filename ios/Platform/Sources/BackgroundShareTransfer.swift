import Foundation
import NetworkInfrastructure

/// 백그라운드 `URLSession`으로 보내는 전송(#204, ADR-IOS-009 결정 3).
/// - `HTTPTransport`로 core `SaveRemoteDataSourceImpl`의 요청을 그대로 보낸다(요청은 core가 만든다, #196 규칙).
/// - `ShareFileUploading`으로 서명 URL에 파일을 PUT한다.
/// 공유 시트가 닫혀 확장이 끝나도 시스템이 전송을 이어 간다. 프로세스가 끝나 결과를 받지 못하면
/// 대기열 칸이 남고, 다음 비우기에서 같은 `Idempotency-Key`로 다시 보내 두 번 저장되지 않는다.
@MainActor
public final class BackgroundShareTransfer: NSObject, HTTPTransport, ShareFileUploading {
    private let baseURL: URL
    private let bodyDirectory: URL
    private var session: URLSession!
    private let collector = TaskCollector()
    /// 시스템이 이 세션의 밀린 이벤트를 모두 넘겼다. 앱 대리자가 받은 완료 처리기를 이때 부른다.
    public var onEventsFinished: (@MainActor () -> Void)? {
        didSet {
            let handler = onEventsFinished
            collector.setFinishEvents { Task { @MainActor in handler?() } }
        }
    }

    /// 전송 하나가 연결을 기다리며 버티는 최대 시간. 넘으면 실패하고 대기열 칸은 다음 비우기에서 다시 보낸다.
    static let resourceTimeout: TimeInterval = 24 * 60 * 60
    /// 이보다 오래된 본문 파일은 끝난 전송의 것이다. 프로세스가 끝나 `defer`로 못 지운 파일을 치운다(U13-A-08).
    static let bodyRetention: TimeInterval = resourceTimeout * 2

    /// - Parameters:
    ///   - identifier: 백그라운드 세션 이름. 앱과 확장이 같은 이름을 쓰면 서로의 전송을 이어받는다.
    ///   - sharedContainerIdentifier: 확장이 쓸 때 필요한 앱 그룹. 전송할 파일은 이 컨테이너 안에 있어야 한다.
    ///   - bodyDirectory: 요청 본문을 파일로 써 둘 폴더(백그라운드 세션은 파일에서만 올린다).
    public init(
        baseURL: URL,
        identifier: String = SharedContainer.backgroundSessionID,
        sharedContainerIdentifier: String? = SharedContainer.appGroupID,
        bodyDirectory: URL
    ) {
        self.baseURL = baseURL
        self.bodyDirectory = bodyDirectory
        super.init()
        let configuration = URLSessionConfiguration.background(withIdentifier: identifier)
        configuration.sharedContainerIdentifier = sharedContainerIdentifier
        configuration.sessionSendsLaunchEvents = true
        configuration.timeoutIntervalForResource = Self.resourceTimeout
        session = URLSession(configuration: configuration, delegate: collector, delegateQueue: nil)
        Self.removeStaleBodies(in: bodyDirectory, olderThan: Self.bodyRetention, now: Date())
    }

    /// `olderThan`보다 오래 고치지 않은 본문 파일을 지운다. 폴더가 없으면 할 일이 없다.
    static func removeStaleBodies(in directory: URL, olderThan age: TimeInterval, now: Date) {
        let fileManager = FileManager.default
        let keys: [URLResourceKey] = [.contentModificationDateKey]
        guard let files = try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: keys) else { return }
        for file in files where file.lastPathComponent.hasPrefix(bodyFilePrefix) {
            guard let modified = try? file.resourceValues(forKeys: Set(keys)).contentModificationDate,
                  now.timeIntervalSince(modified) > age else { continue }
            try? fileManager.removeItem(at: file)
        }
    }

    private static let bodyFilePrefix = "body-"

    // MARK: HTTPTransport

    public func send(_ request: HTTPRequest) async throws(HTTPTransportError) -> HTTPResponse {
        guard let url = URL(string: request.path, relativeTo: baseURL) else { throw .unreachable }
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = request.method.rawValue
        request.headers.forEach { urlRequest.setValue($1, forHTTPHeaderField: $0) }

        let bodyFile: URL
        do {
            bodyFile = try writeBody(request.body ?? "")
        } catch {
            throw .unreachable
        }
        defer { try? FileManager.default.removeItem(at: bodyFile) }

        let result = await perform(session.uploadTask(with: urlRequest, fromFile: bodyFile))
        switch result {
        case .success(let status, let body):
            return HTTPResponse(status: status, body: body)
        case .failure(let error):
            throw error
        }
    }

    // MARK: ShareFileUploading

    public func upload(fileAt url: URL, to uploadURL: String) async -> Bool {
        guard let target = URL(string: uploadURL), ["http", "https"].contains(target.scheme?.lowercased() ?? "") else { return false }
        var request = URLRequest(url: target)
        request.httpMethod = "PUT"
        guard case .success(let status, _) = await perform(session.uploadTask(with: request, fromFile: url)) else { return false }
        return (200..<300).contains(status)
    }

    // MARK: 전송

    private func perform(_ task: URLSessionUploadTask) async -> TaskResult {
        await withCheckedContinuation { continuation in
            collector.register(task.taskIdentifier) { result in continuation.resume(returning: result) }
            task.resume()
        }
    }

    private func writeBody(_ body: String) throws -> URL {
        try FileManager.default.createDirectory(at: bodyDirectory, withIntermediateDirectories: true)
        let file = bodyDirectory.appendingPathComponent("\(Self.bodyFilePrefix)\(UUID().uuidString).json")
        try Data(body.utf8).write(to: file, options: .atomic)
        return file
    }
}

/// 전송 하나의 결과.
enum TaskResult: Sendable {
    case success(status: Int, body: [UInt8])
    case failure(HTTPTransportError)
}

/// 백그라운드 세션 대리자. 대리자 큐에서 불리므로 잠금으로 상태를 지킨다.
private final class TaskCollector: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var received: [Int: Data] = [:]
    private var completions: [Int: @Sendable (TaskResult) -> Void] = [:]

    private var finishEvents: (@Sendable () -> Void)?

    func register(_ taskID: Int, completion: @escaping @Sendable (TaskResult) -> Void) {
        lock.withLock { completions[taskID] = completion }
    }

    func setFinishEvents(_ handler: @escaping @Sendable () -> Void) {
        lock.withLock { finishEvents = handler }
    }

    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        let handler = lock.withLock { finishEvents }
        handler?()
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        lock.withLock { received[dataTask.taskIdentifier, default: Data()].append(data) }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        let (completion, data) = lock.withLock {
            (completions.removeValue(forKey: task.taskIdentifier), received.removeValue(forKey: task.taskIdentifier) ?? Data())
        }
        guard let completion else { return }
        if let error {
            let code = (error as? URLError)?.code
            completion(.failure(code == .cancelled ? .cancelled : code == .timedOut ? .timedOut : .unreachable))
            return
        }
        let status = (task.response as? HTTPURLResponse)?.statusCode ?? 0
        completion(.success(status: status, body: Array(data)))
    }
}
