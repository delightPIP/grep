import FeatureTerminalInterface
import GrepCoreTesting
import ItemDomain
import ItemInfrastructure
import PresentationCommon
import Testing

@testable import FeatureTerminal

/// 공유로 끝내 저장하지 못한 것을 터미널을 열 때 알린다(#269, MOB-003 규칙 6).
@MainActor
struct TerminalShareFailureTests {
    @Test func 열때_쌓인공유실패가있으면_한줄로알리고비우는지() async {
        // given
        let notices = [
            ShareFailureNotice(name: "a.zip", reason: .unsupportedFormat(fileExtension: "zip")),
            ShareFailureNotice(name: "https://example.com/a", reason: .serverError),
        ]
        let fixture = TerminalFixture(shareFailures: notices)

        // when
        await fixture.attach()

        // then
        #expect(fixture.state.lines.contains(.shareFailed(items: notices)))
        #expect(fixture.fakeShareFailures.take().isEmpty)
    }

    @Test func 쌓인공유실패가없으면_줄을더하지않는지() async {
        // given
        let fixture = TerminalFixture()

        // when
        await fixture.attach()

        // then
        #expect(!fixture.state.lines.contains { if case .shareFailed = $0 { true } else { false } })
    }

    @Test func 공유실패함을읽지못할때_터미널을열면_공유실패줄을더하지않는지() async {
        // given
        let fixture = TerminalFixture(shareFailureInbox: UnavailableShareFailureInbox())

        // when
        await fixture.attach()

        // then
        #expect(!fixture.state.lines.contains { if case .shareFailed = $0 { true } else { false } })
    }

    @Test func 공유실패줄을_화면JSON으로옮겼다되돌려도같은지() {
        // given
        let line = TerminalViewState.Line.shareFailed(items: [
            ShareFailureNotice(name: "큰파일.pdf", reason: .tooLarge(fileName: "큰파일.pdf", bytes: 30_000_000)),
        ])

        // when
        let decoded = TerminalViewState.Line(viewJSON: line.viewJSON)

        // then
        #expect(decoded == line)
    }
}

/// 셸이 공유 실패함을 읽지 못한다(Android Kotlin 셸 오류 등).
@MainActor
private final class UnavailableShareFailureInbox: ShareFailureInbox {
    func take() async throws(ShareFailureInboxError) -> [ShareFailureNotice] {
        throw .unavailable
    }
}
