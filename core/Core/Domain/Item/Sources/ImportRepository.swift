import GrepDomain

/// 북마크 가져오기(user-flow 10절, #127). 시작하고 진행을 묻는다.
@MainActor
public protocol ImportRepository: AnyObject {
    func start(html: String, accessToken: String) async -> ImportOutcome
    func status(id: String, accessToken: String) async -> ImportOutcome
}

/// 가져오기 진행.
public struct ImportStatus: Equatable, Sendable {
    public let id: String
    public let isFinished: Bool
    public let total: Int
    public let done: Int
    public let saved: Int
    public let skipped: Int
    public let failed: Int
    public let overLimit: Int
    public let failedUrls: [String]

    public init(
        id: String, isFinished: Bool, total: Int, done: Int,
        saved: Int, skipped: Int, failed: Int, overLimit: Int, failedUrls: [String]
    ) {
        self.id = id
        self.isFinished = isFinished
        self.total = total
        self.done = done
        self.saved = saved
        self.skipped = skipped
        self.failed = failed
        self.overLimit = overLimit
        self.failedUrls = failedUrls
    }
}

/// 가져오기 시작·진행 결과.
public enum ImportOutcome: Equatable {
    case status(ImportStatus)
    /// 진행을 더 물을 수 없다.
    case notFound
    case sessionExpired
    case failed(CommandFailure)
    case cancelled
}
