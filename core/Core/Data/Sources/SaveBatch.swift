#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
import GrepCore

/// 여러 건을 하나씩 저장하고 결과를 합친다(DSK-002, COM-004 규칙 3·8, #336).
/// 한 건이 실패해도 나머지는 저장한다. 파일은 업로드 자리를 받아 올린 뒤 그 자리로 저장한다.
/// 터미널 놓기와 맥 두더지 놓기가 함께 쓴다. 파일을 올리는 방법만 플랫폼마다 다르다.
public enum SaveBatch {
    /// 서명 URL에 파일 바이트를 올린 결과.
    public enum UploadResult: Equatable, Sendable {
        case uploaded
        case failed(SaveFailure)
        case cancelled
    }

    public typealias Upload = @MainActor (_ uploadURL: String) async -> UploadResult

    public enum Item {
        /// 링크·글처럼 바로 저장하는 것.
        case save(ItemsAPI.SaveRequest)
        case file(name: String, size: Int, upload: Upload)
    }

    public enum Outcome: Equatable, Sendable {
        case finished(SaveTally)
        /// 세션이 끝나 남은 것은 저장하지 않았다.
        case sessionExpired
        /// 작업이 취소됐거나 건별 결과를 받는 쪽이 멈췄다.
        case cancelled
    }

    /// [each]는 건마다 (몇 번째, 결과)를 받고, false를 돌려주면 남은 것을 저장하지 않는다.
    /// 세션이 끝난 건은 [each]에 넘기지 않고 `sessionExpired`로 끝낸다.
    @MainActor
    public static func save(
        _ items: [Item],
        transport: any HTTPTransport,
        accessToken: String,
        each: @MainActor (_ index: Int, _ outcome: ItemsAPI.SaveOutcome) -> Bool = { _, _ in true }
    ) async -> Outcome {
        var tally = SaveTally()
        for (index, item) in items.enumerated() {
            let outcome = await save(item, transport: transport, accessToken: accessToken)
            if case .sessionExpired = outcome { return .sessionExpired }
            guard each(index, outcome), !Task.isCancelled else { return .cancelled }
            tally.add(outcome)
        }
        return .finished(tally)
    }

    @MainActor
    private static func save(_ item: Item, transport: any HTTPTransport, accessToken: String) async -> ItemsAPI.SaveOutcome {
        switch item {
        case .save(let request):
            return await ItemsAPI.save(request, transport: transport, accessToken: accessToken, idempotencyKey: UUID())
        case .file(let name, let size, let upload):
            return await saveFile(name: name, size: size, upload: upload, transport: transport, accessToken: accessToken)
        }
    }

    /// 업로드 자리 받기 → 서명 URL로 올리기 → `POST /items {kind: file}`(api/openapi.yaml `createUpload`).
    @MainActor
    private static func saveFile(
        name: String, size: Int, upload: Upload, transport: any HTTPTransport, accessToken: String
    ) async -> ItemsAPI.SaveOutcome {
        let uploadID: String
        switch await ItemsAPI.createUpload(fileName: name, size: size, transport: transport, accessToken: accessToken) {
        case .created(let id, let url):
            switch await upload(url) {
            case .uploaded: uploadID = id
            case .failed(let reason): return .failed(reason)
            case .cancelled: return .cancelled
            }
        case .sessionExpired: return .sessionExpired
        case .failed(let reason): return .failed(reason)
        case .cancelled: return .cancelled
        }
        guard !Task.isCancelled else { return .cancelled }
        return await ItemsAPI.save(.file(uploadID: uploadID), transport: transport, accessToken: accessToken, idempotencyKey: UUID())
    }
}

public extension SaveTally {
    /// 저장 결과 하나를 센다. 취소는 서버 오류 실패로 센다. 세션 만료는 세지 않는다(부르는 쪽이 멈춘다).
    mutating func add(_ outcome: ItemsAPI.SaveOutcome) {
        switch outcome {
        case .saved: addSaved()
        case .duplicate(let item): addAlready(number: item.number)
        case .inTrash: addInTrash()
        case .failed(let failure): addFailure(failure)
        case .cancelled: addFailure(.serverError)
        case .sessionExpired: break
        }
    }
}
