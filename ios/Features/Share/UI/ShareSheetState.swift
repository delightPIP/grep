/// 공유 시트 한 화면(#216, MShareSheet·IosShareStates I1). 묻는 것 없이 결과만 보인다.
public enum ShareSheetState: Equatable, Sendable {
    /// 올리는 중.
    case saving
    /// 저장된 자료 번호. `linkOnly`: 다른 앱이 링크만 넘겼다(MOB-003 규칙 4).
    case saved(number: Int, linkOnly: Bool = false)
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
        case .saved(let number, _): "저장됨 → \(number)번"
        case .savedMany(let count, _): "저장됨 \(count)건"
        case .alreadySaved(let number): "이미 저장됨 → \(number)번 (새로 만들지 않음)"
        case .inTrash(let number): "휴지통에 있음 → \(number)번. 앱에서 되살리기 \(number)"
        case .queued(let count): "올리기 대기 \(count)건"
        case .loginRequired: "저장 안 됨: 로그인 안 됨"
        case .rejected: "저장 안 됨: 받지 않는 형식이거나 너무 큼"
        case .unreadable: "저장 안 됨: 공유한 것을 읽지 못함"
        }
    }

    /// 제목 아래 흐린 줄들.
    public var lines: [String] {
        switch self {
        // MOB-003 사용자 문구: 링크만 받았으면 요약 대신 본문을 못 가져왔다고 알린다.
        case .saved(_, let linkOnly): linkOnly ? ["! 본문 못 가져옴: 공유된 것이 링크뿐"] : ["요약 생성 중"]
        case .savedMany(_, let breakdown): breakdown.isEmpty ? [] : [breakdown]
        case .queued: ["연결되면 올림"]
        case .loginRequired: ["그렙 앱에서 로그인"]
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

    /// 제목 앞 기호(MOB-003 사용자 문구). 올리는 중에는 없다.
    public var symbol: String? {
        switch self {
        case .saving: nil
        case .saved, .savedMany: "✓"
        case .alreadySaved, .inTrash: "!"
        case .queued: "·"
        case .loginRequired, .rejected, .unreadable: "✗"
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

/// 여러 건 공유에서 한 건의 결과. `kind`는 `링크`·`글`·`이미지`·`PDF` 같은 종류 낱말이다.
public enum ShareManyResult: Equatable, Sendable {
    case saved(kind: String)
    case alreadySaved
    case failed
}

extension ShareSheetState {
    /// 여러 건 결과(MOB-003 규칙 5). 저장된 것만 세고, 이미 저장됨·실패는 따로 센다.
    /// 예: `이미지 2 · PDF 1 · 이미 저장됨 1건 · 실패 1건`.
    public static func many(_ results: [ShareManyResult]) -> ShareSheetState {
        let kinds = results.compactMap { result -> String? in
            if case .saved(let kind) = result { return kind }
            return nil
        }
        var order: [String] = []
        for kind in kinds where !order.contains(kind) { order.append(kind) }
        let duplicates = results.filter { $0 == .alreadySaved }.count
        let failures = results.filter { $0 == .failed }.count
        let parts = order.map { kind in "\(kind) \(kinds.filter { $0 == kind }.count)" }
            + (duplicates > 0 ? ["이미 저장됨 \(duplicates)건"] : [])
            + (failures > 0 ? ["실패 \(failures)건"] : [])
        return .savedMany(count: kinds.count, breakdown: parts.joined(separator: " · "))
    }
}
