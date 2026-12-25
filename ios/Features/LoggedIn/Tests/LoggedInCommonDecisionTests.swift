import FeatureArchiveInterface
import FeatureLoggedInAdapter
import FeatureLoggedInUI
import FeatureSettingsInterface
import Foundation
import ItemDomain
import Testing

/// 전체 리뷰 #333 공통 결정의 iOS 보관함·설정 반영(U5-B-09, U8-B2-05, U16-A-11·13·14). 동작은 웹·Android와 같다.
@MainActor
struct LoggedInCommonDecisionTests {
    private func item(_ number: Int, status: ItemStatus = .ready) -> ItemSummary {
        ItemSummary(number: number, kind: .file, title: "사진\(number).png", source: nil, status: status, tags: ["a", "b", "c", "d"], savedAt: "2026-11-26T05:03:00Z")
    }

    @Test func 전체를볼때_서버가전체건수를주면_머리건수로보이는지() {
        // given: U5-B-09
        let model = LoggedInTabsModel(onSignOut: {})

        // when
        model.showArchive(ArchiveState(period: "지난주", items: [item(1)], total: 42))

        // then
        #expect(model.archivePresentation.headCount == 42)
    }

    @Test func 고르기확인에실패했을때_다시를누르면_실패한명령을탭을옮기지않고보내는지() {
        // given: U16-A-11, MOB-002 규칙 9
        var commands: [String] = []
        let model = LoggedInTabsModel(onSignOut: {}, onRunCommand: { commands.append($0) })
        model.selectedTab = .archive
        model.showArchive(ArchiveState(items: [item(5)], pickError: "고르기 5"))

        // when
        model.retryPick()

        // then
        #expect(model.archivePresentation.pickErrorCommand == "고르기 5")
        #expect(commands == ["고르기 5"])
        #expect(model.selectedTab == .archive)
    }

    @Test func 썸네일을못그렸을때_core에썸네일실패를보내는지() {
        // given: U16-A-14
        var sent: [ArchiveViewAction] = []
        let model = LoggedInTabsModel(onArchiveAction: { sent.append($0) }, onSignOut: {})

        // when
        model.thumbnailFailed()

        // then
        #expect(sent == [.thumbnailFailed])
    }

    @Test(arguments: [
        (ItemStatus.processing, "· 요약 생성 중"), (.received, "· 요약 생성 중"),
        (.blocked, "! 본문 못 가져옴"), (.failed, "! 요약 못 만듦"),
    ])
    func 격자칸자료가처리중이거나실패했을때_상태를보이는지(status: ItemStatus, label: String) {
        // given / when: U8-B2-05
        let row = ArchiveItemMapper.mapRow(item(7, status: status), isPicked: false)

        // then
        #expect(row.statusLabel == label)
    }

    @Test func 격자칸자료가준비됐을때_상태를보이지않는지() {
        // given / when
        let row = ArchiveItemMapper.mapRow(item(7), isPicked: false)

        // then
        #expect(row.statusLabel == nil)
    }

    @Test func 설정을받지못했을때_불러오지못함을보이고다시받으면지우는지() {
        // given: U16-A-13
        let model = LoggedInTabsModel(onSignOut: {})
        model.showSettings(SettingsState(status: .error))
        let failed = model.settingsPresentation.isLoadFailed

        // when
        model.showSettings(SettingsState(status: .idle))

        // then
        #expect(failed)
        #expect(!model.settingsPresentation.isLoadFailed)
    }
}
