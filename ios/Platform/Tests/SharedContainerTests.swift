import Foundation
@testable import GrepPlatform
import Testing

struct SharedContainerTests {
    @Test
    func 확장세션이름을만들었을때_앱세션과다르고_공유세션으로알아보는지() {
        // given
        let first = SharedContainer.makeExtensionSessionID()

        // when
        let second = SharedContainer.makeExtensionSessionID()

        // then
        #expect(first != SharedContainer.backgroundSessionID)
        #expect(first != second)
        #expect(SharedContainer.isShareSession(first))
        #expect(SharedContainer.isShareSession(SharedContainer.backgroundSessionID))
    }

    @Test
    func 다른세션이름일때_공유세션으로보지않는지() {
        // given
        let identifier = "com.example.other-session"

        // when
        let isShare = SharedContainer.isShareSession(identifier)

        // then
        #expect(!isShare)
    }
}
