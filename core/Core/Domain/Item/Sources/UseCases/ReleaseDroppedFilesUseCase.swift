/// 다 쓴 파일을 놓는다(COM-004). 플랫폼이 잡고 있던 바이트를 버린다. 기다리지 않는다.
@MainActor
public protocol ReleaseDroppedFilesUseCase {
    func execute(_ files: [DroppedFile])
}

public struct ReleaseDroppedFilesUseCaseImpl: ReleaseDroppedFilesUseCase {
    private let files: any DroppedFileStore

    public init(files: any DroppedFileStore) {
        self.files = files
    }

    public func execute(_ dropped: [DroppedFile]) {
        dropped.forEach { files.release($0.id) }
    }
}
