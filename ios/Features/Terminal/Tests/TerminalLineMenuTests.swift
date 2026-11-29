@testable import FeatureTerminalUI
import Testing

/// 줄 메뉴 시트와 묶음 이름 시트(#215, 시안 M3·M9, MOB-002 규칙 3). 메뉴 동작은 친 명령과 같은 명령으로 보낸다.
struct TerminalLineMenuTests {
    private func row(number: Int, isPicked: Bool) -> TerminalItemRow {
        TerminalItemRow(
            number: number,
            title: "자료 \(number)",
            meta: "example.com · 2026-11-26 14:03",
            summary: nil,
            summaryIsWarning: false,
            matchLabel: nil,
            tags: [],
            isPicked: isPicked
        )
    }

    @Test func 고른것이없을때_고르지않은줄의메뉴를만들면_열기고르기이것만넘기기버리기차례인지() {
        // given / when
        let items = TerminalLineMenu.items(for: row(number: 131, isPicked: false), pickedNumbers: [])

        // then
        #expect(items == [
            TerminalLineMenuItem(label: "열기", command: "열기 131", isDestructive: false),
            TerminalLineMenuItem(label: "고르기", command: "고르기 131", isDestructive: false),
            TerminalLineMenuItem(label: "이것만 넘기기", command: "넘기기", isDestructive: false, picksFirst: true),
            TerminalLineMenuItem(label: "버리기", command: "버리기 131", isDestructive: true),
        ])
    }

    @Test func 이줄만골라져있을때_메뉴를만들면_고르지않고바로넘기는지() {
        // given / when
        let items = TerminalLineMenu.items(for: row(number: 131, isPicked: true), pickedNumbers: [131])

        // then
        #expect(items.contains(TerminalLineMenuItem(label: "이것만 넘기기", command: "넘기기", isDestructive: false)))
    }

    @Test func 다른자료가골라져있을때_메뉴를만들면_이것만넘기기를빼는지() {
        // given / when
        let items = TerminalLineMenu.items(for: row(number: 131, isPicked: false), pickedNumbers: [7])

        // then
        #expect(!items.contains { $0.label == "이것만 넘기기" })
    }

    @Test func 고른줄의메뉴는_고르기대신빼기인지() {
        // given / when
        let items = TerminalLineMenu.items(for: row(number: 131, isPicked: true), pickedNumbers: [131])

        // then
        #expect(items[1] == TerminalLineMenuItem(label: "빼기", command: "고르기 빼기 131", isDestructive: false))
    }

    @Test func 줄메뉴머리는_번호와메타를잇는지() {
        // given / when
        let meta = TerminalLineMenu.meta(for: row(number: 131, isPicked: false))

        // then
        #expect(meta == "131번 · example.com · 2026-11-26 14:03")
    }

    @Test(arguments: [("굿즈조사", "묶음 굿즈조사"), ("  겨울캠페인 ", "묶음 겨울캠페인")])
    func 묶음이름을넣으면_앞뒤빈칸을떼고묶음명령을만드는지(name: String, command: String) {
        // given / when / then
        #expect(TerminalBundleNameSheet.command(for: name) == command)
    }

    @Test func 묶음이름이비었으면_명령을만들지않는지() {
        // given / when / then
        #expect(TerminalBundleNameSheet.command(for: "   ") == nil)
    }
}
