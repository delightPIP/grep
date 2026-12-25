/// 넘길 글을 클립보드에 넣는다(COM-008). 플랫폼이 막아 넣지 못하면 false다.
@MainActor
public protocol CopyHandoffTextUseCase {
    func execute(_ text: String) async -> Bool
}

public struct CopyHandoffTextUseCaseImpl: CopyHandoffTextUseCase {
    private let clipboard: any HandoffClipboard

    public init(clipboard: any HandoffClipboard) {
        self.clipboard = clipboard
    }

    public func execute(_ text: String) async -> Bool {
        await clipboard.copy(text)
    }
}
