import FileInfrastructure
import ItemDomain

/// 플랫폼 파일 기능(`FilePort`)으로 놓은 파일의 바이트를 다룬다.
@MainActor
public final class DroppedFileStoreImpl: DroppedFileStore {
    private let files: any FilePort

    public init(files: any FilePort) {
        self.files = files
    }

    public func upload(_ fileID: String, to uploadURL: String) async -> SaveUploadResult {
        do {
            try await files.upload(fileID, to: uploadURL)
            return .uploaded
        } catch {
            return switch error {
            case .cancelled: .cancelled
            case .unreachable: .failed(.disconnected)
            case .timedOut: .failed(.timedOut)
            case .rejected, .missingFile: .failed(.serverError)
            }
        }
    }

    public func readText(_ fileID: String) async -> String? {
        try? await files.readText(fileID)
    }

    public func release(_ fileID: String) {
        files.releaseLater(fileID)
    }
}
