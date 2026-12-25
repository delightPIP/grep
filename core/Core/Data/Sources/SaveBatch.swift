#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
import ItemDomain
import NetworkInfrastructure

/// 여러 건을 하나씩 저장하고 결과를 합친다(DSK-002, COM-004 규칙 3·8, #336).
/// 한 건이 실패해도 나머지는 저장한다. 파일은 업로드 자리를 받아 올린 뒤 그 자리로 저장한다.
/// 터미널 놓기와 맥 두더지 놓기가 함께 쓴다. 파일을 올리는 방법만 플랫폼마다 다르다.
public enum SaveBatch {
    public typealias UploadResult = SaveUploadResult
    public typealias Upload = SaveBatchItem.Upload
    public typealias Item = SaveBatchItem
    public typealias Outcome = SaveBatchOutcome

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
            let fileName: String? = if case .file(let name, _, _) = item { name } else { nil }
            tally.add(outcome, fileName: fileName)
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
