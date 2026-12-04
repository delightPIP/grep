@testable import GrepBridge
import GrepAndroid
import RIBsChannel

/// 앱 채널로 나간 메시지를 모은다. 테스트가 Kotlin 대신 받는다.
@MainActor
final class RecordingChannelHost: ChannelHost {
    private(set) var messages: [String] = []

    func send(_ message: String) { messages.append(message) }

    func mounted(_ feature: String) -> Bool {
        messages.contains { $0.contains("\"op\":\"mount\"") && $0.contains("\"feature\":\"\(feature)\"") }
    }
}

/// 테스트용 앱 채널 하나와 그 위의 피처 화면 만들기.
@MainActor
struct ChannelFixture {
    let host = RecordingChannelHost()
    let channel: Channel

    init() {
        channel = Channel(host: host)
    }

    var screens: AndroidChannelScreens { AppChannelScreens.make(channel) }
}
