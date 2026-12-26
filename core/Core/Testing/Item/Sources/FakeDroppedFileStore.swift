import ItemDomain

/// 올린 파일과 놓은 파일을 모으는 `DroppedFileStore`.
@MainActor
public final class FakeDroppedFileStore: DroppedFileStore {
    public private(set) var uploads: [(fileID: String, uploadURL: String)] = []
    public private(set) var released: [String] = []
    public var uploadResult: SaveUploadResult = .uploaded
    /// `readText`가 돌려줄 글. 없는 파일이면 nil.
    public var texts: [String: String] = [:]
    /// 읽을 때마다 답하기 전에 부른다. 읽는 사이에 끼어드는 일을 만든다.
    public var onRead: (() -> Void)?

    public init() {}

    public func upload(_ fileID: String, to uploadURL: String) async -> SaveUploadResult {
        uploads.append((fileID, uploadURL))
        return uploadResult
    }

    public func readText(_ fileID: String) async -> String? {
        onRead?()
        return texts[fileID]
    }

    public func release(_ fileID: String) { released.append(fileID) }
}
