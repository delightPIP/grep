import Foundation
import GrepAndroid
import GrepAppRoot
import RIBsChannel

/// 플랫폼 포트를 채널 프록시(bridge-gen 생성)로 만든다. Kotlin이 생성된 `<Port>Shell`로 처리한다(ADR-0026).
@MainActor
enum ChannelPorts {
    /// 전체 앱이 쓰는 포트. 공유 실패함도 Kotlin 셸이 처리한다.
    static func platform(on channel: Channel) -> PlatformServices {
        let call = call(on: channel)
        return PlatformServices(
            authService: AuthServiceChannelProxy(call: call),
            httpTransport: HTTPTransportChannelProxy(call: call),
            clipboard: ClipboardPortChannelProxy(call: call),
            files: FilePortChannelProxy(call: call),
            historyStore: HistoryStoreChannelProxy(call: call),
            shareFailures: ShareFailureInboxChannelProxy(call: call)
        )
    }

    /// 공유 저장 세션이 쓰는 포트(인증·HTTP·파일).
    static func shareSaver(on channel: Channel) -> ShareSaver {
        let call = call(on: channel)
        let authService = AuthServiceChannelProxy(call: call)
        let httpTransport = HTTPTransportChannelProxy(call: call)
        return ShareSaver(
            session: { await ShareSaveAssembly.makeSession(authService: authService, httpTransport: httpTransport) },
            files: FilePortChannelProxy(call: call)
        )
    }

    /// Kotlin `ShareSaveRequest`의 값. `kind`는 `link`·`text`·`file`, 파일이면 `value`가 등록한 이름표다.
    nonisolated static func shareRequest(kind: String, value: String, fileName: String, fileSize: Int64) -> ShareSaveRequest? {
        switch kind {
        case "link": .link(value)
        case "text": .text(value)
        case "file": .file(id: value, name: fileName, size: Int(fileSize))
        default: nil
        }
    }

    private static func call(on channel: Channel) -> @MainActor (String, String, JSONValue) async -> ShellCallResult {
        { port, method, args in await channel.call(port: port, method: method, args: args) }
    }
}
