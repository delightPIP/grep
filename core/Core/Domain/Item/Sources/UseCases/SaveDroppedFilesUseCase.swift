/// 끌어다 놓은 파일을 하나씩 올려 저장한다(COM-004 규칙 3·8). 한 파일이 실패해도 나머지는 저장한다.
/// 파일은 놓지 않는다. 다 쓴 때는 부른 쪽이 `ReleaseDroppedFilesUseCase`로 알린다.
@MainActor
public protocol SaveDroppedFilesUseCase {
    /// [each]는 파일마다 (몇 번째, 결과)를 받고, false면 남은 것을 저장하지 않는다.
    /// 세션이 끝난 파일은 [each]에 넘기지 않고 `sessionExpired`로 끝낸다.
    func execute(
        _ files: [DroppedFile], each: @MainActor (_ index: Int, _ outcome: SaveOutcome) -> Bool
    ) async -> SaveBatchOutcome
}

public struct SaveDroppedFilesUseCaseImpl: SaveDroppedFilesUseCase {
    private let repository: any SaveRepository
    private let files: any DroppedFileStore

    public init(repository: any SaveRepository, files: any DroppedFileStore) {
        self.repository = repository
        self.files = files
    }

    public func execute(
        _ dropped: [DroppedFile], each: @MainActor (_ index: Int, _ outcome: SaveOutcome) -> Bool
    ) async -> SaveBatchOutcome {
        let items = dropped.map { file in
            SaveBatchItem.file(name: file.name, size: file.size) { [files] url in await files.upload(file.id, to: url) }
        }
        return await repository.save(items, each: each)
    }
}
