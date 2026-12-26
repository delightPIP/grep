/// 공유로 받은 것을 저장하는 동안의 로그인 하나. 칸을 넣은 계정인지 확인한 뒤 다른 계정으로 저장하지 않게
/// 계정과 저장 UseCase를 묶는다(COM-006, MOB-003). 저장을 시작할 때마다 새로 받는다.
@MainActor
public struct ShareSaveSession {
    /// 로그인한 계정. 읽지 못하면 nil.
    public let subject: String?
    public let saveItem: any SaveItemUseCase
    public let createUpload: any CreateUploadUseCase

    public init(subject: String?, saveItem: any SaveItemUseCase, createUpload: any CreateUploadUseCase) {
        self.subject = subject
        self.saveItem = saveItem
        self.createUpload = createUpload
    }
}
