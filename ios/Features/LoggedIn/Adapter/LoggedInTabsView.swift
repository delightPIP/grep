import FeatureLoggedInUI
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// 하단 탭(넓으면 레일·사이드바, COM-011) 컨테이너에 터미널·보관함·설정 화면을 엮는 어댑터 뷰.
public struct LoggedInTabsView<TerminalContent: View>: View {
    @Bindable private var model: LoggedInTabsModel
    private let trashModel: TrashScreenModel?
    private let hidesTabBar: Bool
    private let terminalContent: () -> TerminalContent
    private let itemDetailContent: ((Int) -> AnyView)?
    @State private var isSettingsModalPresented = false
    @State private var isTrashOpen = false

    /// `trashModel`이 없으면 설정의 `휴지통`은 `준비 중`으로 막아 둔다.
    public init(
        model: LoggedInTabsModel,
        trashModel: TrashScreenModel? = nil,
        hidesTabBar: Bool = false,
        itemDetailContent: ((Int) -> AnyView)? = nil,
        @ViewBuilder terminalContent: @escaping () -> TerminalContent
    ) {
        self.model = model
        self.trashModel = trashModel
        self.hidesTabBar = hidesTabBar
        self.terminalContent = terminalContent
        self.itemDetailContent = itemDetailContent
    }

    public var body: some View {
        GeometryReader { geometry in
            container(layout: LoggedInLayout.forWidth(geometry.size.width))
        }
    }

    private func container(layout: LoggedInLayout) -> some View {
        LoggedInTabContainerView(
            selectedTab: $model.selectedTab,
            layout: layout,
            // 설정 화면의 시트는 설정 탭이 보일 때만 탭 막대를 가린다(U12-A-04).
            hidesTabBar: hidesTabBar || (isSettingsModalPresented && model.selectedTab == .settings) || model.isPickingInArchive,
            // 웹 사이드바처럼 보관함 구역 중 묶음만 보인다.
            sidebarSections: model.archivePresentation.sections.filter { $0.id == "bundle" },
            onSelectSection: { id in
                model.selectedTab = .archive
                model.selectArchiveSection(id)
            },
            onReselectTab: { tab in
                model.reselect(tab: tab)
            }
        ) {
            terminalContent()
        } archiveContent: {
            archiveContent(layout: layout)
        } settingsContent: {
            settingsContent
        }
        .sheet(isPresented: Binding(
            get: { layout != .sidebar && model.openedItemNumber != nil },
            set: { if !$0 { model.closeItem() } }
        )) {
            // ARC-011 규칙 8: 좁은 화면은 새 화면으로 연다.
            if let number = model.openedItemNumber, let itemDetailContent {
                itemDetailContent(number)
                    .presentationDetents([.large])
            }
        }
        .onChange(of: model.settingsResetToRootTrigger) { _, _ in
            // MOB-001 규칙 8: 설정 탭을 다시 누르면 설정 첫 화면으로 돌아간다.
            isTrashOpen = false
        }
        .onChange(of: isTrashOpen) { _, _ in
            // 휴지통 화면이 시트를 연 채 사라지면 닫힘 알림이 오지 않는다(U12-A-04).
            isSettingsModalPresented = false
        }
        .onChange(of: model.selectedTab, initial: true) { _, tab in
            // 레일·사이드바에서는 키보드가 떠 있어도 탭을 옮길 수 있다. 숨은 입력칸의 초점을 푼다(U12-A-07).
            Self.endEditing()
            // 탭을 열 때마다 core에 알린다. 늦게 온 응답은 core가 버린다.
            switch tab {
            case .archive: model.openArchive()
            case .settings:
                model.openSettings()
                // 휴지통 화면은 탭에 다시 들어올 때도 새로 받는다(U12-A-05).
                if isTrashOpen, let trashModel {
                    Task { await trashModel.refresh() }
                }
            case .terminal: break
            }
        }
    }

    /// 넓은 화면(사이드바)은 목록 오른쪽 칸에 자세히 보기를 연다(ARC-011 규칙 8, COM-011 규칙 1).
    @ViewBuilder
    private func archiveContent(layout: LoggedInLayout) -> some View {
        if layout == .sidebar, let number = model.openedItemNumber, let itemDetailContent {
            HStack(spacing: 0) {
                archiveList
                Divider()
                itemDetailContent(number)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        } else {
            archiveList
        }
    }

    private var archiveList: some View {
            ArchiveView(
                presentation: model.archivePresentation,
                scrollToTopTrigger: model.archiveScrollToTopTrigger,
                onRefresh: {
                    await model.refreshArchive()
                },
                onLoadMore: {
                    model.loadMoreArchive()
                },
                onTogglePick: { number in
                    model.togglePick(number: number)
                },
                onMovePickedToTerminal: {
                    model.moveToTerminalForHandoff()
                },
                onClearPicked: {
                    model.clearPicked()
                },
                onSelectSection: { id in
                    model.selectArchiveSection(id)
                },
                onOpenItem: itemDetailContent == nil ? nil : { number in
                    model.openItem(number: number)
                },
                onSelectPeriod: { label in
                    model.selectArchivePeriod(label)
                },
                onBackHome: {
                    model.goArchiveHome()
                },
                onSearch: { text in
                    model.searchArchive(text)
                },
                onOpenTrash: {
                    model.openTrashInTerminal()
                },
                onBundlePicked: model.canStageBundle ? { model.stageBundleForPicked() } : nil,
                onRetryPick: { model.retryPick() },
                onThumbnailFailed: { model.thumbnailFailed() },
                onSaveSearch: { model.saveShownSearch() },
                onDeleteSearch: { model.deleteShownSearch() }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private static func endEditing() {
        #if canImport(UIKit)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
    }

    @ViewBuilder
    private var settingsContent: some View {
        if isTrashOpen, let trashModel {
            TrashView(
                presentation: trashModel.presentation,
                onBack: { isTrashOpen = false },
                onRefresh: { await trashModel.refresh() },
                onLoadMore: { Task { await trashModel.loadMore() } },
                onRevive: { number in Task { await trashModel.revive(number: number) } },
                onEmpty: { Task { await trashModel.empty() } },
                onModalVisibilityChange: { visible in
                    isSettingsModalPresented = visible
                }
            )
            .task { await trashModel.refresh() }
        } else {
            SettingsView(
                presentation: model.settingsPresentation,
                resetToRootTrigger: model.settingsResetToRootTrigger,
                onSignOut: {
                    model.requestSignOut()
                },
                onOpenTrash: trashModel.map { _ in { isTrashOpen = true } },
                onSignOutEverywhere: {
                    model.requestSignOutEverywhere()
                },
                onDisconnect: { number in
                    model.requestDisconnect(number: number)
                },
                onShowConnectionAddress: {
                    model.showConnectionAddress()
                },
                onModalVisibilityChange: { visible in
                    isSettingsModalPresented = visible
                },
                onRetryLoad: {
                    model.openSettings()
                }
            )
        }
    }
}
