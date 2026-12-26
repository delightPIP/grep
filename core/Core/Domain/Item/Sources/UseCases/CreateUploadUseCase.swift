/// 파일 업로드 자리를 받는다. 받은 URL에 바이트를 올린 뒤 `.file(uploadID:)`로 저장한다(COM-004).
@MainActor
public protocol CreateUploadUseCase {
    func execute(fileName: String, size: Int) async -> UploadSlotOutcome
}

public struct CreateUploadUseCaseImpl: CreateUploadUseCase {
    private let repository: any SaveRepository

    public init(repository: any SaveRepository) {
        self.repository = repository
    }

    public func execute(fileName: String, size: Int) async -> UploadSlotOutcome {
        await repository.createUpload(fileName: fileName, size: size)
    }
}
