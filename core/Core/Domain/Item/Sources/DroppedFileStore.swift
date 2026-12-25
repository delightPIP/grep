/// 끌어다 놓은 파일의 바이트(COM-004). 바이트는 플랫폼이 들고 있고 `DroppedFile.id`로만 가리킨다.
/// `ItemInfrastructure`가 플랫폼 파일 기능으로 구현한다.
@MainActor
public protocol DroppedFileStore: AnyObject {
    /// 서명 URL에 바이트를 올린다.
    func upload(_ fileID: String, to uploadURL: String) async -> SaveUploadResult
    /// 파일을 글로 읽는다. 읽지 못하면 nil이다.
    func readText(_ fileID: String) async -> String?
    /// 더 쓰지 않는다고 알리고 기다리지 않는다.
    func release(_ fileID: String)
}
