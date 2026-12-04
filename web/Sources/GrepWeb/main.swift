import GrepAppRoot
import JavaScriptEventLoop
import JavaScriptKit

// 브라우저 쪽 진입점. 앱은 JS(`web/app.ts`)가 시작한다. JS가 넘기는 것은 앱 채널 호스트(`web/support/app-channel.ts`) 하나다.
// 로그인·HTTP·클립보드·파일·기록 포트는 채널로 부르고, JS는 생성 인터페이스(`support/generated/view-state.ts`의 `*Shell`)로 처리한다(ADR-0024).
@JS func startGrepApp(channelHost: any ChannelHostBridge) {
    nonisolated(unsafe) let channelHost = channelHost
    MainActor.assumeIsolated {
        let channel = AppChannel.start(host: channelHost)
        let platform = AppChannel.platform(on: channel, deviceTime: BrowserTime.deviceTime())
        GrepWebApp.start(viewFactory: WebViewFactory(channel: channel), platform: platform)
        WebMole.start(platform: platform)
    }
}

JavaScriptEventLoop.installGlobalExecutor()
