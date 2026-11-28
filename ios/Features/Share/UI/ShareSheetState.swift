/// 공유 시트 한 화면(#216, MShareSheet·IosShareStates I1). 묻는 것 없이 결과만 보인다.
public enum ShareSheetState: Equatable, Sendable {
    /// 올리는 중.
    case saving
    case saved(title: String, source: String)
    case savedMany(count: Int, breakdown: String)
    case alreadySaved(number: Int)
    case inTrash(number: Int)
    case queued(count: Int)
    case loginRequired
    case rejected
    case unreadable

    public var headline: String {
        switch self {
        case .saving: "저장하는 중"
        case .saved: "저장됨"
        case .savedMany(let count, _): "저장됨 \(count)건"
        case .alreadySaved(let number): "이미 저장됨 → \(number)번 (새로 만들지 않음)"
        case .inTrash(let number): "휴지통에 있음 → \(number)번. 앱에서 되살리기 \(number)"
        case .queued(let count): "올리기 대기 \(count)건"
        case .loginRequired: "저장 안 됨: 로그인 필요"
        case .rejected: "저장 안 됨: 받지 않는 형식이거나 너무 큼"
        case .unreadable: "저장 안 됨: 공유한 것을 읽지 못함"
        }
    }

    /// 제목 아래 흐린 줄들.
    public var lines: [String] {
        switch self {
        case .saved(let title, let source): [title, source.isEmpty ? "방금" : "\(source) · 방금"]
        case .savedMany(_, let breakdown): breakdown.isEmpty ? [] : [breakdown]
        case .queued: ["연결되면 올림. 앱을 닫아도 이어짐"]
        case .loginRequired: ["그렙 앱에서 먼저 로그인해야 저장됨. 공유한 링크는 저장하지 않음"]
        case .saving, .alreadySaved, .inTrash, .rejected, .unreadable: []
        }
    }

    /// 2초 뒤 저절로 닫히는지. 이미 저장됨·실패는 사용자가 읽고 닫는다.
    public var autoCloses: Bool {
        switch self {
        case .saved, .savedMany, .queued: true
        case .saving, .alreadySaved, .inTrash, .loginRequired, .rejected, .unreadable: false
        }
    }

    public var isFailure: Bool {
        switch self {
        case .loginRequired, .rejected, .unreadable: true
        default: false
        }
    }

    public var footer: String? {
        if autoCloses { return "→ 2초 뒤 닫힘 · 시트에 손대면 멈춤" }
        if case .loginRequired = self { return "→ 닫기를 누를 때까지 열림" }
        return nil
    }
}
