import ItemDomain

/// 가져오기 시작 요청(api/openapi.yaml `startImport`).
public struct ImportStartDTO: Encodable, Equatable, Sendable {
    let html: String
}

/// 가져오기 진행(api/openapi.yaml `getImport`).
public struct ImportStatusDTO: Decodable, Equatable, Sendable {
    private static let finishedState = "finished"

    let id: String
    let state: String
    let total: Int
    let done: Int
    let saved: Int
    let skipped: Int
    let failed: Int
    let overLimit: Int
    let failedUrls: [String]

    func toDomain() -> ImportStatus {
        ImportStatus(
            id: id, isFinished: state == Self.finishedState, total: total, done: done, saved: saved, skipped: skipped,
            failed: failed, overLimit: overLimit, failedUrls: failedUrls
        )
    }
}

/// 저장한 샘플의 번호 범위(api/openapi.yaml `saveSamples`).
public struct SampleRangeDTO: Decodable, Equatable, Sendable {
    let firstNumber: Int
    let lastNumber: Int
}
