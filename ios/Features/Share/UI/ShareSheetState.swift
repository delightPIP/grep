/// 공유 시트 한 화면(#216, MShareSheet·IosShareStates I1). 묻는 것 없이 결과만 보인다.
public enum ShareSheetState: Equatable, Sendable {
    /// 올리는 중.
    case saving
    /// 저장된 자료 번호. `linkOnly`: 다른 앱이 링크만 넘겼다(MOB-003 규칙 4).
    case saved(number: Int, linkOnly: Bool = false)
    case savedMany(count: Int, breakdown: String)
    /// 여러 건이 모두 이미 저장돼 있었다(MOB-003 규칙 5).
    case alreadySavedMany(count: Int)
    case alreadySaved(number: Int)
    case inTrash(number: Int)
    case queued(count: Int)
    case loginRequired
    /// 거절됐는데 이유를 모른다.
    case rejected
    /// 공유한 것이 모두 형식·크기로 거절됐다. 받은 순서대로 한 건에 이유 하나씩이다(COM-004).
    case rejectedBecause([ShareRejection])
    case unreadable

    public var headline: String {
        switch self {
        case .saving: "저장하는 중"
        case .saved(let number, _): "저장됨 → \(number)번"
        case .savedMany(let count, _): "저장됨 \(count)건"
        case .alreadySavedMany(let count): "이미 저장됨 \(count)건"
        case .alreadySaved(let number): "이미 저장됨 → \(number)번"
        case .inTrash(let number): "휴지통에 있음 → \(number)번. 되살리기 \(number)"
        case .queued(let count): "올리기 대기 \(count)건"
        case .loginRequired: "저장 안 됨: 로그인 안 됨"
        case .rejected: "저장 안 됨: 받지 않는 형식이거나 너무 큼"
        case .rejectedBecause(let reasons): "저장 안 됨: \(Self.joinedTexts(of: reasons))"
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
        case .saving, .alreadySavedMany, .alreadySaved, .inTrash, .rejected, .rejectedBecause, .unreadable: []
        }
    }

    /// 첨부 일부를 읽지 못했으면 그 줄을 덧붙인다(MOB-003 규칙 10). 올리는 중이거나 아무것도 다루지 않은 상태에는 붙이지 않는다.
    public func lines(hasUnreadable: Bool) -> [String] {
        switch self {
        case .saving, .loginRequired, .unreadable: lines
        case .saved, .savedMany, .alreadySavedMany, .alreadySaved, .inTrash, .queued, .rejected, .rejectedBecause:
            hasUnreadable ? lines + ["! 일부 첨부를 읽지 못함"] : lines
        }
    }

    /// 2초 뒤 저절로 닫히는지. 한 건의 이미 저장됨·실패는 사용자가 읽고 닫는다.
    public var autoCloses: Bool {
        switch self {
        case .saved, .savedMany, .alreadySavedMany, .queued: true
        case .saving, .alreadySaved, .inTrash, .loginRequired, .rejected, .rejectedBecause, .unreadable: false
        }
    }

    /// 제목 앞 기호(MOB-003 사용자 문구). 올리는 중에는 없다.
    public var symbol: String? {
        switch self {
        case .saving: nil
        case .saved, .savedMany, .alreadySavedMany: "✓"
        case .alreadySaved, .inTrash: "!"
        case .queued: "·"
        case .loginRequired, .rejected, .rejectedBecause, .unreadable: "✗"
        }
    }

    public var isFailure: Bool {
        switch self {
        case .loginRequired, .rejected, .rejectedBecause, .unreadable: true
        default: false
        }
    }

    public var footer: String? {
        if autoCloses { return "→ 2초 뒤 닫힘 · 시트에 손대면 멈춤" }
        if case .loginRequired = self { return "→ 닫기를 누를 때까지 열림" }
        return nil
    }
}

/// 형식·크기로 거절된 한 건의 이유. 크기는 바이트다.
public enum ShareRejection: Equatable, Sendable {
    /// COM-005 값: 파일 하나 크기 상한.
    private static let fileLimitMegabytes = 20
    private static let bytesPerMegabyte = 1_048_576.0

    case unsupportedFormat(fileExtension: String)
    case tooLarge(fileName: String, bytes: Int)
    case textTooLarge(bytes: Int, limitMegabytes: Int)

    /// `저장 안 됨: ` 뒤에 붙는 COM-004·COM-005 사용자 문구.
    var text: String {
        switch self {
        case .unsupportedFormat(let fileExtension): "받지 않는 형식 (.\(fileExtension))"
        case .tooLarge(let fileName, let bytes): "\(Self.fileLimitMegabytes)MB 넘음 (\(fileName) · \(Self.megabytes(bytes)))"
        case .textTooLarge(let bytes, let limitMegabytes): "\(limitMegabytes)MB 넘음 (글 · \(Self.megabytes(bytes)))"
        }
    }

    /// 소수 첫째 자리까지 올린다(터미널·두더지와 같은 규칙). `20MB 넘음 (… · 20MB)`처럼 모순되게 보이지 않게 한다.
    private static func megabytes(_ bytes: Int) -> String {
        let tenths = Int((Double(bytes) / bytesPerMegabyte * 10).rounded(.up))
        return tenths % 10 == 0 ? "\(tenths / 10)MB" : "\(tenths / 10).\(tenths % 10)MB"
    }
}

/// 여러 건 공유에서 한 건의 결과. `kind`는 `링크`·`글`·`이미지`·`PDF`·`파일` 같은 종류 낱말이다.
public enum ShareManyResult: Equatable, Sendable {
    case saved(kind: String)
    case alreadySaved
    case failed
}

extension ShareSheetState {
    /// 공유한 것이 모두 거절됐을 때. 아는 이유가 없으면 이유 없는 거절이다.
    public static func allRejected(_ reasons: [ShareRejection]) -> ShareSheetState {
        reasons.isEmpty ? .rejected : .rejectedBecause(reasons)
    }

    /// 여러 건이면 두더지처럼 이유를 ` · `로 잇는다. 같은 문구는 한 번만 쓴다.
    private static func joinedTexts(of reasons: [ShareRejection]) -> String {
        let texts = reasons.map(\.text)
        return texts.indices
            .filter { texts.firstIndex(of: texts[$0]) == $0 }
            .map { texts[$0] }
            .joined(separator: " · ")
    }

    /// 여러 건 결과(MOB-003 규칙 5). 저장된 것만 세고, 이미 저장됨·실패는 따로 센다.
    /// 예: `이미지 2 · PDF 1 · 이미 저장됨 1건 · 실패 1건`. 모두 이미 저장됨이면 `저장됨 0건` 대신 그 건수를 제목으로 쓴다.
    public static func many(_ results: [ShareManyResult]) -> ShareSheetState {
        if !results.isEmpty, results.allSatisfy({ $0 == .alreadySaved }) { return .alreadySavedMany(count: results.count) }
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
