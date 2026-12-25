/// 저장 요청(api/openapi.yaml `saveItem`).
public enum SaveRequest: Equatable, Sendable {
    case link(url: String)
    case text(String)
    /// `POST /uploads`로 받은 자리에 올린 파일.
    case file(uploadID: String)
}

/// 저장 결과.
public enum SaveOutcome: Equatable, Sendable {
    case saved(ItemSummary)
    /// COM-001: 같은 자료가 있어 새로 만들지 않았다.
    case duplicate(ItemSummary)
    /// COM-001 규칙 7: 같은 자료가 휴지통에 있다.
    case inTrash(ItemSummary)
    case sessionExpired
    case failed(SaveFailure)
    case cancelled
}

/// 파일 업로드 자리 받기 결과(api/openapi.yaml `createUpload`).
public enum UploadSlotOutcome: Equatable, Sendable {
    /// 이 URL로 바이트를 올린 뒤 `uploadID`로 저장한다.
    case created(uploadID: String, uploadURL: String)
    case sessionExpired
    case failed(SaveFailure)
    case cancelled
}

/// 서명 URL에 파일 바이트를 올린 결과.
public enum SaveUploadResult: Equatable, Sendable {
    case uploaded
    case failed(SaveFailure)
    case cancelled
}

/// 여러 건 저장(DSK-002, COM-004 규칙 3·8)의 한 건.
public enum SaveBatchItem {
    public typealias Upload = @MainActor (_ uploadURL: String) async -> SaveUploadResult

    /// 링크·글처럼 바로 저장하는 것.
    case save(SaveRequest)
    /// 업로드 자리를 받아 [upload]로 올린 뒤 저장한다.
    case file(name: String, size: Int, upload: Upload)
}

/// 여러 건 저장 결과.
public enum SaveBatchOutcome: Equatable, Sendable {
    case finished(SaveTally)
    /// 세션이 끝나 남은 것은 저장하지 않았다.
    case sessionExpired
    /// 작업이 취소됐거나 건별 결과를 받는 쪽이 멈췄다.
    case cancelled
}

public extension SaveTally {
    /// 저장 결과 하나를 센다. 취소는 서버 오류 실패로 센다. 세션 만료는 세지 않는다(부르는 쪽이 멈춘다).
    mutating func add(_ outcome: SaveOutcome, fileName: String? = nil) {
        switch outcome {
        case .saved: addSaved()
        case .duplicate(let item): addAlready(number: item.number)
        case .inTrash(let item): addInTrash(number: item.number)
        case .failed(let failure): addFailure(failure, fileName: fileName)
        case .cancelled: addFailure(.serverError, fileName: fileName)
        case .sessionExpired: break
        }
    }
}
