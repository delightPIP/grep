import FeatureShareUI
import GrepCore
import GrepPlatform

extension ShareSheetState {
    /// 흐름 결과를 시트 한 화면으로 옮긴다.
    init(_ outcome: ShareFlowOutcome, inputs: [ShareInput]) {
        switch outcome {
        case .loginRequired: self = .loginRequired
        case .queued(let count): self = .queued(count: count)
        case .rejected: self = .rejected
        case .rejectedBecause(let failures): self = .allRejected(failures.compactMap(Self.rejection))
        case .unreadable: self = .unreadable
        case .done(let items) where items.count == 1:
            self = items[0].map { Self.single($0, linkOnly: Self.isLinkOnly(inputs)) } ?? .rejected
        case .done(let items):
            self = .many(zip(items, inputs).map { item, input in Self.result(item, input: input) })
        }
    }

    /// MOB-003 규칙 4: 다른 앱이 링크 하나만 넘겼다.
    private static func isLinkOnly(_ inputs: [ShareInput]) -> Bool {
        guard inputs.count == 1, case .link = inputs[0] else { return false }
        return true
    }

    private static func single(_ item: ShareSavedItem, linkOnly: Bool) -> ShareSheetState {
        switch item {
        case .saved(let number, _, _): .saved(number: number, linkOnly: linkOnly)
        case .duplicate(let number): .alreadySaved(number: number)
        case .inTrash(let number): .inTrash(number: number)
        }
    }

    /// 형식·크기 거절만 옮긴다. 망 문제는 거절이 아니라 대기열에 남는다(MOB-003 규칙 3).
    private static func rejection(_ failure: SaveFailure) -> ShareRejection? {
        switch failure {
        case .unsupportedFormat(let fileExtension): .unsupportedFormat(fileExtension: fileExtension)
        case .tooLarge(let fileName, let bytes): .tooLarge(fileName: fileName, bytes: bytes)
        case .textTooLarge(let bytes, let limitMegabytes): .textTooLarge(bytes: bytes, limitMegabytes: limitMegabytes)
        case .disconnected, .timedOut, .serverError, .unreadable: nil
        }
    }

    private static func result(_ item: ShareSavedItem?, input: ShareInput) -> ShareManyResult {
        switch item {
        case .saved: .saved(kind: kind(of: input))
        case .duplicate, .inTrash: .alreadySaved
        case nil: .failed
        }
    }

    private static func kind(of input: ShareInput) -> String {
        switch input {
        case .link: "링크"
        case .text: "글"
        case .file(_, let name): name.lowercased().hasSuffix(".pdf") ? "PDF" : "이미지"
        }
    }
}
