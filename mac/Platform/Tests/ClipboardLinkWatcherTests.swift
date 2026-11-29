import AppKit
import GrepCore
import GrepCoreTesting
import GrepMacPlatform
import Testing

@MainActor
private final class FakePasteboard: PasteboardReading {
    var changeCount = 0
    var text: String?
    var types: [NSPasteboard.PasteboardType] = [.string]
    private(set) var readCount = 0

    func string() -> String? {
        readCount += 1
        return text
    }

    func copy(_ text: String, types: [NSPasteboard.PasteboardType] = [.string]) {
        changeCount += 1
        self.text = text
        self.types = types
    }
}

struct LinkTextTests {
    @Test func 글전체가링크일때_판정하면_앞뒤공백을빼고링크를주는지() {
        // given
        let copied = "  https://example.com/a?b=1\n"

        // when
        let link = LinkText.asLink(copied)

        // then
        #expect(link == "https://example.com/a?b=1")
    }

    @Test func 글속에링크가섞였거나http가아니면_판정하면_링크로보지않는지() {
        // given / when / then
        #expect(LinkText.asLink("이거 봐 https://example.com/a") == nil)
        #expect(LinkText.asLink("ftp://example.com/a") == nil)
        #expect(LinkText.asLink("example.com") == nil)
        #expect(LinkText.asLink("") == nil)
    }
}

@MainActor
struct ClipboardLinkWatcherTests {
    private let pasteboard = FakePasteboard()
    private let sleeper = FakeSleeper()

    private func start(isOn: Bool, onLink: @escaping @MainActor (String) -> Void) -> ClipboardLinkWatcher {
        let watcher = ClipboardLinkWatcher(pasteboard: pasteboard, sleeper: sleeper, isOn: { isOn }, onLink: onLink)
        watcher.start()
        return watcher
    }

    @Test func 링크를복사했을때_1초안에알리는지() async {
        // given
        var links: [String] = []
        let watcher = start(isOn: true) { links.append($0) }
        await runCurrent()

        // when
        pasteboard.copy("https://example.com/a")
        await sleeper.advance(by: ClipboardLinkWatcher.interval)

        // then
        #expect(links == ["https://example.com/a"])
        watcher.stop()
    }

    @Test func 같은내용을다시읽을때_한번만알리는지() async {
        // given
        var links: [String] = []
        let watcher = start(isOn: true) { links.append($0) }
        await runCurrent()
        pasteboard.copy("https://example.com/a")

        // when
        await sleeper.advance(by: ClipboardLinkWatcher.interval)
        await sleeper.advance(by: ClipboardLinkWatcher.interval)

        // then
        #expect(links.count == 1)
        watcher.stop()
    }

    @Test func 숨김표시가있을때_읽지않는지() async {
        // given
        var links: [String] = []
        let watcher = start(isOn: true) { links.append($0) }
        await runCurrent()

        // when
        pasteboard.copy("https://example.com/a", types: [.string, NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")])
        await sleeper.advance(by: ClipboardLinkWatcher.interval)

        // then
        #expect(links.isEmpty)
        #expect(pasteboard.readCount == 0)
        watcher.stop()
    }

    @Test func 알림이꺼져있을때_내용을읽지않는지() async {
        // given
        var links: [String] = []
        let watcher = start(isOn: false) { links.append($0) }
        await runCurrent()

        // when
        pasteboard.copy("https://example.com/a")
        await sleeper.advance(by: ClipboardLinkWatcher.interval)

        // then
        #expect(links.isEmpty)
        #expect(pasteboard.readCount == 0)
        watcher.stop()
    }

    @Test func 시작전에복사한것은_알리지않는지() async {
        // given
        pasteboard.copy("https://example.com/old")
        var links: [String] = []
        let watcher = start(isOn: true) { links.append($0) }
        await runCurrent()

        // when
        await sleeper.advance(by: ClipboardLinkWatcher.interval)

        // then
        #expect(links.isEmpty)
        watcher.stop()
    }
}
