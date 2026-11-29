import SwiftUI

// 하단 탭 컨테이너(MOB-001, MTabBar.dc.html). 폭이 넓으면 왼쪽 레일·사이드바로 바꾼다(COM-011).
// 탭을 옮겨도 각 탭의 상태를 유지하고(규칙 6), 보고 있는 탭을 다시 누르면 재선택 콜백을 알린다(규칙 8).
// 배치가 바뀌어도 세 화면은 다시 만들지 않는다(COM-011 규칙 5).

public enum LoggedInTab: Int, CaseIterable, Equatable, Sendable {
    case terminal = 0
    case archive = 1
    case settings = 2

    public var title: String {
        switch self {
        case .terminal: "터미널"
        case .archive: "보관함"
        case .settings: "설정"
        }
    }

    public var systemImage: String {
        switch self {
        case .terminal: "terminal"
        case .archive: "archivebox"
        case .settings: "slider.horizontal.3"
        }
    }
}

public struct LoggedInTabContainerView<
    TerminalContent: View,
    ArchiveContent: View,
    SettingsContent: View
>: View {
    @Binding private var selectedTab: LoggedInTab
    private let layout: LoggedInLayout
    private let hidesTabBar: Bool
    /// 사이드바의 보관함 구역(웹 `ArchiveSidebar`처럼 묶음만). 레일·탭에는 없다.
    private let sidebarSections: [ArchiveSection]
    private let onSelectSection: ((String) -> Void)?
    private let onReselectTab: ((LoggedInTab) -> Void)?
    private let terminalContent: () -> TerminalContent
    private let archiveContent: () -> ArchiveContent
    private let settingsContent: () -> SettingsContent

    public init(
        selectedTab: Binding<LoggedInTab>,
        layout: LoggedInLayout = .tabs,
        hidesTabBar: Bool = false,
        sidebarSections: [ArchiveSection] = [],
        onSelectSection: ((String) -> Void)? = nil,
        onReselectTab: ((LoggedInTab) -> Void)? = nil,
        @ViewBuilder terminalContent: @escaping () -> TerminalContent,
        @ViewBuilder archiveContent: @escaping () -> ArchiveContent,
        @ViewBuilder settingsContent: @escaping () -> SettingsContent
    ) {
        self._selectedTab = selectedTab
        self.layout = layout
        self.hidesTabBar = hidesTabBar
        self.sidebarSections = sidebarSections
        self.onSelectSection = onSelectSection
        self.onReselectTab = onReselectTab
        self.terminalContent = terminalContent
        self.archiveContent = archiveContent
        self.settingsContent = settingsContent
    }

    private let palette = LoggedInPalette.dark

    public var body: some View {
        // 화면 묶음은 한 자리에 두고 이동 줄만 바꾼다. 배치가 바뀌어도 화면 상태가 남는다(COM-011 규칙 5).
        HStack(spacing: 0) {
            if layout != .tabs {
                sideNav
                Rectangle().fill(palette.line).frame(width: 1)
            }
            VStack(spacing: 0) {
                screens
                if layout == .tabs, !hidesTabBar {
                    tabBar
                }
            }
        }
        .background(palette.surface.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private var screens: some View {
        ZStack {
            tabSlot(isSelected: selectedTab == .terminal) {
                terminalContent()
            }
            tabSlot(isSelected: selectedTab == .archive) {
                archiveContent()
            }
            tabSlot(isSelected: selectedTab == .settings) {
                settingsContent()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func select(_ tab: LoggedInTab) {
        if selectedTab == tab {
            onReselectTab?(tab)
        } else {
            selectedTab = tab
        }
    }

    // MARK: 레일·사이드바(COM-011 규칙 1·2)

    private var sideNav: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(LoggedInTab.allCases, id: \.self) { tab in
                    sideNavItem(tab)
                    if tab == .archive, layout == .sidebar {
                        sidebarSectionList
                    }
                }
            }
            .padding(.vertical, 12)
            .padding(.horizontal, layout == .sidebar ? 8 : 4)
        }
        .scrollIndicators(.hidden)
        .frame(width: layout == .sidebar ? LoggedInLayout.sidebarWidth : LoggedInLayout.railWidth)
        .background(palette.surfaceRaised.ignoresSafeArea())
    }

    private func sideNavItem(_ tab: LoggedInTab) -> some View {
        let isSelected = selectedTab == tab
        return Button {
            select(tab)
        } label: {
            Group {
                if layout == .sidebar {
                    HStack(spacing: 8) {
                        Image(systemName: tab.systemImage).frame(width: 20)
                        Text(tab.title)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12)
                } else {
                    VStack(spacing: 2) {
                        Image(systemName: tab.systemImage).font(.system(size: 18))
                        Text(tab.title).font(.system(size: 12, design: .monospaced))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
            }
            .font(.system(size: 14, weight: isSelected ? .bold : .regular, design: .monospaced))
            .foregroundStyle(isSelected ? palette.ink : palette.inkMuted)
            .frame(minHeight: 44)
            .background(isSelected ? palette.surface : Color.clear, in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tab_\(tab.rawValue)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var sidebarSectionList: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(sidebarSections) { section in
                if let title = section.title {
                    Text(title)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(palette.inkMuted)
                        .padding(.top, 12)
                        .padding(.horizontal, 8)
                }
                ForEach(section.entries) { entry in
                    Button {
                        onSelectSection?(entry.id)
                    } label: {
                        HStack(spacing: 8) {
                            Text(entry.label).lineLimit(1).truncationMode(.tail)
                            Spacer(minLength: 0)
                            if let count = entry.count {
                                Text("\(count)").foregroundStyle(palette.inkMuted)
                            }
                        }
                        .font(.system(size: 14, design: .monospaced))
                        .foregroundStyle(entry.isCurrent ? palette.prompt : palette.ink)
                        .padding(.horizontal, 8)
                        .frame(minHeight: 32)
                        .background(entry.isCurrent ? palette.surface : Color.clear, in: RoundedRectangle(cornerRadius: 6))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(entry.isCurrent ? .isSelected : [])
                }
            }
        }
        .padding(.leading, 12)
        .padding(.bottom, 8)
    }

    private func tabSlot<Content: View>(
        isSelected: Bool,
        @ViewBuilder content: () -> Content
    ) -> some View {
        content()
            .opacity(isSelected ? 1 : 0)
            .allowsHitTesting(isSelected)
            .accessibilityHidden(!isSelected)
    }

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(LoggedInTab.allCases, id: \.self) { tab in
                let isSelected = selectedTab == tab
                Button {
                    select(tab)
                } label: {
                    VStack(spacing: 2) {
                        Image(systemName: tab.systemImage)
                            .font(.system(size: 18, weight: isSelected ? .bold : .regular))
                        Text(tab.title)
                            .font(.system(size: 12, weight: isSelected ? .bold : .regular, design: .monospaced))
                    }
                    .foregroundStyle(isSelected ? palette.prompt : palette.inkMuted)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .overlay(alignment: .top) {
                        Rectangle()
                            .fill(isSelected ? palette.prompt : Color.clear)
                            .frame(height: 2)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("tab_\(tab.rawValue)")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .background(palette.surfaceRaised.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) {
            Rectangle().fill(palette.line).frame(height: 1)
        }
    }
}
