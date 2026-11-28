import FeatureShareUI
import GrepPlatform

extension ShareSheetState {
    /// 흐름 결과를 시트 한 화면으로 옮긴다.
    init(_ outcome: ShareFlowOutcome, inputs: [ShareInput]) {
        switch outcome {
        case .loginRequired: self = .loginRequired
        case .queued(let count): self = .queued(count: count)
        case .rejected: self = .rejected
        case .unreadable: self = .unreadable
        case .done(let items) where items.count == 1: self = Self.single(items[0])
        case .done(let items): self = .savedMany(count: items.count, breakdown: Self.breakdown(inputs))
        }
    }

    private static func single(_ item: ShareSavedItem) -> ShareSheetState {
        switch item {
        case .saved(_, let title, let source): .saved(title: title, source: source ?? "")
        case .duplicate(let number): .alreadySaved(number: number)
        case .inTrash(let number): .inTrash(number: number)
        }
    }

    /// 예: `이미지 2 · PDF 1`.
    private static func breakdown(_ inputs: [ShareInput]) -> String {
        let labels = inputs.map { input -> String in
            switch input {
            case .link: "링크"
            case .text: "글"
            case .file(_, let name): name.lowercased().hasSuffix(".pdf") ? "PDF" : "이미지"
            }
        }
        let order = ["링크", "글", "이미지", "PDF"]
        return order.compactMap { label in
            let count = labels.filter { $0 == label }.count
            return count > 0 ? "\(label) \(count)" : nil
        }.joined(separator: " · ")
    }
}
