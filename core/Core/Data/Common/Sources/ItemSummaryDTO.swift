import ItemDomain

/// 자료 한 건(api/openapi.yaml `ItemSummary`). 자료·묶음·찾기 응답이 함께 쓴다.
public struct ItemSummaryDTO: Decodable, Equatable, Sendable {
    public enum Kind: String, Decodable, Sendable {
        case link
        case text
        case file
    }

    public enum Status: String, Decodable, Sendable {
        case received
        case processing
        case ready
        case blocked
        case failed
    }

    public enum BlockedReason: String, Decodable, Sendable {
        case loginRequired = "login_required"
        case accessDenied = "access_denied"
        case disallowedURL = "disallowed_url"
        case encrypted
        case noText = "no_text"
    }

    public enum SummarySource: String, Decodable, Sendable {
        case ai
        case user
    }

    public enum MatchLocation: String, Decodable, Sendable {
        case title
        case source
        case summary
        case body
        case imageText
        case tag
    }

    public let number: Int
    public let kind: Kind
    public let title: String
    public let source: String?
    public let status: Status
    public let blockedReason: BlockedReason?
    public let listSummary: String?
    public let summarySource: SummarySource?
    public let partialNote: String?
    public let tags: [String]
    public let matchedIn: MatchLocation?
    public let savedAt: String
    public let previewUrl: String?

    public init(
        number: Int,
        kind: Kind,
        title: String,
        source: String? = nil,
        status: Status,
        blockedReason: BlockedReason? = nil,
        listSummary: String? = nil,
        summarySource: SummarySource? = nil,
        partialNote: String? = nil,
        tags: [String] = [],
        matchedIn: MatchLocation? = nil,
        savedAt: String,
        previewUrl: String? = nil
    ) {
        self.number = number
        self.kind = kind
        self.title = title
        self.source = source
        self.status = status
        self.blockedReason = blockedReason
        self.listSummary = listSummary
        self.summarySource = summarySource
        self.partialNote = partialNote
        self.tags = tags
        self.matchedIn = matchedIn
        self.savedAt = savedAt
        self.previewUrl = previewUrl
    }

    public func toDomain() -> ItemSummary {
        ItemSummary(
            number: number, kind: kind.toDomain(), title: title, source: source, status: status.toDomain(),
            blockedReason: blockedReason?.toDomain(), listSummary: listSummary, summarySource: summarySource?.toDomain(),
            partialNote: partialNote, tags: tags, matchedIn: matchedIn?.toDomain(), savedAt: savedAt, previewUrl: previewUrl
        )
    }
}

private extension ItemSummaryDTO.Kind {
    func toDomain() -> ItemKind {
        switch self {
        case .link: .link
        case .text: .text
        case .file: .file
        }
    }
}

private extension ItemSummaryDTO.Status {
    func toDomain() -> ItemStatus {
        switch self {
        case .received: .received
        case .processing: .processing
        case .ready: .ready
        case .blocked: .blocked
        case .failed: .failed
        }
    }
}

private extension ItemSummaryDTO.BlockedReason {
    func toDomain() -> ItemDomain.BlockedReason {
        switch self {
        case .loginRequired: .loginRequired
        case .accessDenied: .accessDenied
        case .disallowedURL: .disallowedURL
        case .encrypted: .encrypted
        case .noText: .noText
        }
    }
}

private extension ItemSummaryDTO.SummarySource {
    func toDomain() -> ItemDomain.SummarySource {
        switch self {
        case .ai: .ai
        case .user: .user
        }
    }
}

private extension ItemSummaryDTO.MatchLocation {
    func toDomain() -> ItemDomain.MatchLocation {
        switch self {
        case .title: .title
        case .source: .source
        case .summary: .summary
        case .body: .body
        case .imageText: .imageText
        case .tag: .tag
        }
    }
}
