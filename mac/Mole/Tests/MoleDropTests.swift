import FeatureDesktop
import Foundation
import GrepMacPlatform
import Testing
@testable import FeatureMacMole

/// 두더지에 놓은 것을 읽어 저장에 넘기고 결과 소식으로 바꾼다(DSK-002).
@MainActor
struct MoleDropTests {
    private func links(_ count: Int) -> [NSItemProvider] {
        (0..<count).map { NSItemProvider(object: URL(string: "https://example.com/\($0)")! as NSURL) }
    }

    @Test func 링크25개를놓았을때_저장하면_앞20개만넘기고나머지수를알리는지() async {
        // given: DSK-002 규칙 13, 값 한 번에 놓는 항목 수 20개
        var saved: [DroppedThing] = []

        // when
        let event = await MoleDrop.save(links(25)) { things in
            saved = things
            return MoleDropResult(saved: things.count)
        }

        // then
        #expect(saved == (0..<20).map { .link("https://example.com/\($0)") })
        #expect(event == .dropFinished(MoleDropResult(saved: 20), skipped: 5))
    }

    @Test func 링크20개를놓았을때_저장하면_모두넘기고나머지가없는지() async {
        // given: 경계
        var saved = 0

        // when
        let event = await MoleDrop.save(links(20)) { things in
            saved = things.count
            return MoleDropResult(saved: things.count)
        }

        // then
        #expect(saved == 20)
        #expect(event == .dropFinished(MoleDropResult(saved: 20)))
    }

    @Test func 로그인전일때_놓으면_받을수없음인지() async {
        // given / when
        let event = await MoleDrop.save(links(1)) { _ in nil }

        // then: DSK-002 규칙 11
        #expect(event == .dropUnavailable)
    }

    @Test func 놓은것을하나도받지못했을때_저장하면_읽지못함인지() async {
        // given / when
        let event = await MoleDrop.save([]) { _ in MoleDropResult(saved: 1) }

        // then: DSK-002 규칙 12
        #expect(event == .dropFinished(MoleDropResult(failures: [.unreadable])))
    }
}
