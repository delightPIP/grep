/// 놓은 북마크 파일로 가져오기를 시작한다(#127, user-flow 10절). 첫 파일만 HTML 글로 읽어 보낸다.
@MainActor
public protocol StartImportUseCase {
    /// 읽었든 못 읽었든 [files]를 모두 놓는다. 읽지 못하면 `서버 오류` 실패다.
    func execute(files: [DroppedFile]) async -> ImportOutcome
}

public struct StartImportUseCaseImpl: StartImportUseCase {
    private let repository: any ImportRepository
    private let files: any DroppedFileStore

    public init(repository: any ImportRepository, files: any DroppedFileStore) {
        self.repository = repository
        self.files = files
    }

    public func execute(files dropped: [DroppedFile]) async -> ImportOutcome {
        guard let file = dropped.first else { return .cancelled }
        let html = await files.readText(file.id)
        // 글을 읽었으면 파일은 더 쓰지 않는다. 진행을 묻는 동안 잡고 있지 않는다.
        dropped.forEach { files.release($0.id) }
        guard !Task.isCancelled else { return .cancelled }
        guard let html else { return .failed(.serverError) }
        return await repository.start(html: html)
    }
}
