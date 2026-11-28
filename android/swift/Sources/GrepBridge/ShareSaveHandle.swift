import Foundation
import GrepAndroid

/// Kotlin 작업자가 구현한다(`:feature:share:adapter`의 `ShareSaveWorker`).
public protocol ShareSaveCallback {
    /// `ShareSaveEncoder`가 만든 UTF-8 JSON을 받는다.
    func complete(resultJson: String)
}

/// 공유로 받은 자료 한 건을 저장한다(#220). `SwiftBridge.installPlatformPorts`가 넣은 HTTP·인증·파일 포트를 쓴다.
/// 앱 화면(RIB 트리) 없이도 부를 수 있다. 메인 스레드에서 부른다.
public final class ShareSaveHandle: Sendable {
    public init() {}

    /// `kind`는 `link`·`text`·`file`. 파일이면 `value`가 `FilePort`에 등록한 이름표다.
    public func save(
        kind: String,
        value: String,
        fileName: String,
        fileSize: Int64,
        idempotencyKey: String,
        callback: any ShareSaveCallback
    ) {
        nonisolated(unsafe) let callback = callback
        MainActor.assumeIsolated {
            guard let authService, let httpTransport, let filePort,
                  let request = ShareSaveHandle.request(kind: kind, value: value, fileName: fileName, fileSize: fileSize) else {
                // 포트가 아직 없거나(앱이 막 내려감) 모르는 종류면 다시 시도하게 둔다.
                callback.complete(resultJson: ShareSaveEncoder.encode(.retryable(.serverError)))
                return
            }
            let key = UUID(uuidString: idempotencyKey) ?? UUID()
            let saver = ShareSaver(authService: authService, httpTransport: httpTransport, files: filePort)
            Task { @MainActor in
                let outcome = await saver.save(request, idempotencyKey: key)
                callback.complete(resultJson: ShareSaveEncoder.encode(outcome))
            }
        }
    }

    static func request(kind: String, value: String, fileName: String, fileSize: Int64) -> ShareSaveRequest? {
        switch kind {
        case "link": .link(value)
        case "text": .text(value)
        case "file": .file(id: value, name: fileName, size: Int(fileSize))
        default: nil
        }
    }
}
