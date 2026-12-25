import SwiftUI

/// 보관함 탭 순수 SwiftUI 뷰(MOB-001, 시안 `MobileArchive.dc.html` · `MList.dc.html` · `MPickBar.dc.html`).
public struct ArchiveView: View {
    let presentation: ArchivePresentation
    let scrollToTopTrigger: Int
    let onRefresh: @MainActor () async -> Void
    let onLoadMore: () -> Void
    let onTogglePick: ((Int) -> Void)?
    let onMovePickedToTerminal: (() -> Void)?
    let onClearPicked: (() -> Void)?
    let onSelectSection: ((String) -> Void)?
    let onOpenItem: ((Int) -> Void)?
    let onSelectPeriod: ((String) -> Void)?
    let onBackHome: (() -> Void)?
    let onSearch: ((String) -> Void)?
    let onOpenTrash: (() -> Void)?
    let onBundlePicked: (() -> Void)?
    /// `✗ 고르기 안 됨 · 다시`의 `다시`(U16-A-11).
    let onRetryPick: (() -> Void)?
    /// 격자 썸네일을 못 그렸다(U16-A-14).
    let onThumbnailFailed: (() -> Void)?
    /// 머리줄 `이 찾기 저장`(ARC-012 규칙 10).
    let onSaveSearch: (() -> Void)?
    /// 머리줄 `지우기`(ARC-012 규칙 11).
    let onDeleteSearch: (() -> Void)?

    public init(
        presentation: ArchivePresentation,
        scrollToTopTrigger: Int = 0,
        onRefresh: @escaping @MainActor () async -> Void,
        onLoadMore: @escaping () -> Void,
        onTogglePick: ((Int) -> Void)? = nil,
        onMovePickedToTerminal: (() -> Void)? = nil,
        onClearPicked: (() -> Void)? = nil,
        onSelectSection: ((String) -> Void)? = nil,
        onOpenItem: ((Int) -> Void)? = nil,
        onSelectPeriod: ((String) -> Void)? = nil,
        onBackHome: (() -> Void)? = nil,
        onSearch: ((String) -> Void)? = nil,
        onOpenTrash: (() -> Void)? = nil,
        onBundlePicked: (() -> Void)? = nil,
        onRetryPick: (() -> Void)? = nil,
        onThumbnailFailed: (() -> Void)? = nil,
        onSaveSearch: (() -> Void)? = nil,
        onDeleteSearch: (() -> Void)? = nil
    ) {
        self.presentation = presentation
        self.scrollToTopTrigger = scrollToTopTrigger
        self.onRefresh = onRefresh
        self.onLoadMore = onLoadMore
        self.onTogglePick = onTogglePick
        self.onMovePickedToTerminal = onMovePickedToTerminal
        self.onClearPicked = onClearPicked
        self.onSelectSection = onSelectSection
        self.onOpenItem = onOpenItem
        self.onSelectPeriod = onSelectPeriod
        self.onBackHome = onBackHome
        self.onSearch = onSearch
        self.onOpenTrash = onOpenTrash
        self.onBundlePicked = onBundlePicked
        self.onRetryPick = onRetryPick
        self.onThumbnailFailed = onThumbnailFailed
        self.onSaveSearch = onSaveSearch
        self.onDeleteSearch = onDeleteSearch
    }

    private let palette = LoggedInPalette.system

    public var body: some View {
        VStack(spacing: 0) {
            GrepTopBar(
                title: "보관함",
                status: presentation.statusText,
                plain: true,
                statusAccessibilityId: "archiveStatusText"
            )
            contentBody
            if presentation.pickedCount > 0 {
                GrepPickBar(
                    count: presentation.pickedCount,
                    summary: presentation.pickedSummary,
                    onMoveToTerminal: { onMovePickedToTerminal?() },
                    onBundle: onBundlePicked,
                    onClear: { onClearPicked?() }
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.surface.ignoresSafeArea())
    }

    @ViewBuilder
    private var contentBody: some View {
        if presentation.isLoading && presentation.items.isEmpty {
            loadingView
        } else if presentation.isFailed, presentation.items.isEmpty {
            errorView
        } else if presentation.items.isEmpty {
            emptyView
        } else {
            itemListView
        }
    }

    /// 들어간 화면은 로딩·오류 때도 `‹ 보관함` 머리를 둔다. 계속 실패하는 조건에서 빠져나갈 길이다(U12-A-06).
    /// 첫 화면은 풀 조건이 없어 머리 없이 그대로 둔다.
    @ViewBuilder
    private var stateTopArea: some View {
        if !presentation.isHome {
            topArea
                .padding(.horizontal, 16)
                .padding(.top, 12)
        }
    }

    private var loadingView: some View {
        VStack(spacing: 12) {
            stateTopArea
            Spacer()
            ProgressView()
                .tint(palette.prompt)
            Text("· 자료 불러오는 중")
                .scaledFont(size: 14, design: .monospaced)
                .foregroundStyle(palette.inkMuted)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("archiveLoadingView")
    }

    /// 보관함 고르기 확인 실패 줄(MOB-002 규칙 9, U16-A-11).
    private var pickErrorLine: some View {
        HStack(spacing: 0) {
            Text("✗ 고르기 안 됨 · ")
                .foregroundStyle(palette.danger)
            Button {
                onRetryPick?()
            } label: {
                Text("다시")
                    .bold()
                    .underline()
                    .foregroundStyle(palette.command)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("archivePickRetry")
        }
        .scaledFont(size: 12, design: .monospaced)
        .padding(.top, 6)
    }

    private var errorView: some View {
        VStack(alignment: .leading, spacing: 0) {
            stateTopArea
            errorBody
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityIdentifier("archiveErrorView")
    }

    private var errorBody: some View {
        VStack(alignment: .leading, spacing: 12) {
            Spacer()
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("✗")
                    .scaledFont(size: 14, weight: .bold, design: .monospaced)
                    .foregroundStyle(palette.danger)
                Text("불러오기 안 됨")
                    .scaledFont(size: 14, design: .monospaced)
                    .foregroundStyle(palette.ink)
            }
            GrepUIButton("다시 시도", kind: .secondary, size: .md) {
                Task { await onRefresh() }
            }
            .accessibilityIdentifier("archiveRetryButton")
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var emptyView: some View {
        ScrollView {
            topArea
                .padding(.horizontal, 16)
                .padding(.top, 12)
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("·")
                        .scaledFont(size: 14, weight: .bold, design: .monospaced)
                        .foregroundStyle(palette.command)
                    Text("자료 0건")
                        .scaledFont(size: 14, weight: .bold, design: .monospaced)
                        .foregroundStyle(palette.ink)
                }
                Text("터미널 탭에서 링크나 글을 저장하면 여기에 최근 순으로 모입니다.")
                    .scaledFont(size: 14, design: .monospaced)
                    .foregroundStyle(palette.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
                GrepUIButton("새로고침", kind: .secondary, size: .md) {
                    Task { await onRefresh() }
                }
                .accessibilityIdentifier("archiveRefreshButton")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
        }
        .refreshable {
            await onRefresh()
        }
        .accessibilityIdentifier("archiveEmptyView")
    }

    private var itemListView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    Color.clear.frame(height: 1).id("archiveTop")
                    topArea

                    if presentation.isImageGrid {
                        ArchiveImageGrid(
                            items: presentation.items,
                            palette: palette,
                            onTogglePick: onTogglePick,
                            onOpenItem: onOpenItem,
                            onThumbnailFailed: onThumbnailFailed
                        )
                        .padding(.top, 8)
                    } else {
                        ForEach(presentation.items) { item in
                            mobileListRow(item)
                        }

                        Text("· 왼쪽 칸: 고르기")
                            .scaledFont(size: 12, design: .monospaced)
                            .foregroundStyle(palette.inkMuted)
                            .padding(.top, 10)
                    }

                    if presentation.pickErrorCommand != nil {
                        pickErrorLine
                    }

                    if presentation.isFailed {
                        HStack(spacing: 8) {
                            Text("✗ 불러오기 안 됨")
                                .scaledFont(size: 12, design: .monospaced)
                                .foregroundStyle(palette.danger)
                            Spacer()
                            // 다시 받기와 더 보기 중 무엇이 실패했는지 core가 알려 주지 않으므로 첫 쪽부터 다시 받는다.
                            GrepUIButton("다시 시도", kind: .ghost, size: .sm) {
                                Task { await onRefresh() }
                            }
                        }
                        .padding(.top, 8)
                    }

                    if presentation.isLoadingMore {
                        HStack(spacing: 8) {
                            ProgressView()
                                .controlSize(.small)
                                .tint(palette.prompt)
                            Text("· 더 불러오는 중")
                                .scaledFont(size: 12, design: .monospaced)
                                .foregroundStyle(palette.inkMuted)
                        }
                        .frame(minHeight: 44, alignment: .leading)
                    } else if presentation.hasMore {
                        Button(action: onLoadMore) {
                            HStack(spacing: 4) {
                                Text("→")
                                    .foregroundStyle(palette.inkMuted)
                                Text("더 보기")
                                    .underline()
                                    .foregroundStyle(palette.command)
                            }
                            .scaledFont(size: 14, weight: .bold, design: .monospaced)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("archiveMoreButton")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 16)
            }
            .refreshable {
                await onRefresh()
            }
            .onChange(of: scrollToTopTrigger) { _, _ in
                withAnimation(.easeOut(duration: 0.15)) {
                    proxy.scrollTo("archiveTop", anchor: .top)
                }
            }
            .accessibilityIdentifier("archiveItemList")
        }
    }

    /// 시안 `MList.dc.html`: 왼쪽 44pt 체크박스 칸 + 번호(4ch) + 제목·메타 두 줄.
    // MARK: - 첫 화면·들어간 화면(ARC-007 규칙 13, 웹과 같음)

    /// 첫 화면은 찾기 칸·구역 버튼·휴지통과 `전체` 제목, 들어간 화면은 `‹ 보관함` 머리와 날짜 칩 줄.
    @ViewBuilder
    private var topArea: some View {
        if presentation.isHome {
            VStack(alignment: .leading, spacing: 10) {
                if let onSearch {
                    ArchiveSearchField(palette: palette, onSearch: onSearch)
                }
                sectionsView
                if let onOpenTrash {
                    Button(action: onOpenTrash) {
                        Text("휴지통")
                            .underline()
                            .scaledFont(size: 13, design: .monospaced)
                            .foregroundStyle(palette.command)
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("archiveTrash")
                }
                Text("전체")
                    .scaledFont(size: 14, weight: .bold, design: .monospaced)
                    .foregroundStyle(palette.ink)
                    .accessibilityAddTraits(.isHeader)
            }
        } else {
            VStack(alignment: .leading, spacing: 4) {
                ArchiveEnteredHead(
                    title: presentation.filterTitle,
                    count: presentation.headCount,
                    savedSearchControl: presentation.savedSearchControl,
                    palette: palette,
                    onBack: { onBackHome?() },
                    onSaveSearch: { onSaveSearch?() },
                    onDeleteSearch: { onDeleteSearch?() }
                )
                periodRow
            }
        }
    }

    // MARK: - 구역(#213, ARC-007)

    /// 목록 위 구역. 구역마다 칩 한 줄을 가로로 밀어 본다. 누르면 그 조건으로 목록을 거른다.
    @ViewBuilder
    private var sectionsView: some View {
        if !presentation.sections.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                // 첫 화면 자체가 전체라 `전체` 칸은 두지 않는다(웹과 같음).
                ForEach(presentation.sections.filter { $0.title != nil }) { section in
                    VStack(alignment: .leading, spacing: 4) {
                        if let title = section.title {
                            Text(title)
                                .scaledFont(size: 12, design: .monospaced)
                                .foregroundStyle(palette.inkMuted)
                                .accessibilityAddTraits(.isHeader)
                        }
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(section.entries) { entry in
                                    sectionChip(entry)
                                }
                            }
                        }
                    }
                }
            }
            .accessibilityIdentifier("archiveSections")
        }
    }

    private func sectionChip(_ entry: ArchiveSectionEntry) -> some View {
        Button {
            onSelectSection?(entry.id)
        } label: {
            HStack(spacing: 6) {
                Text(entry.label)
                    .foregroundStyle(entry.isCurrent ? palette.command : palette.ink)
                if let count = entry.count {
                    Text("\(count)")
                        .foregroundStyle(palette.inkMuted)
                }
            }
            .scaledFont(size: 13, design: .monospaced)
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(entry.isCurrent ? palette.select : palette.surfaceRaised)
            .clipShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(entry.count.map { "\(entry.label) \($0)건" } ?? entry.label)
        .accessibilityAddTraits(entry.isCurrent ? .isSelected : [])
    }

    /// 날짜 더하기 칩 줄(ARC-007 규칙 12, 웹 `PeriodRow`). 걸린 날짜는 `✕`를 붙이고, 다시 누르면 푼다.
    @ViewBuilder
    private var periodRow: some View {
        if !presentation.periodChips.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("날짜 더하기")
                    .scaledFont(size: 12, design: .monospaced)
                    .foregroundStyle(palette.inkMuted)
                    .accessibilityAddTraits(.isHeader)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(presentation.periodChips) { chip in
                            periodChip(chip)
                        }
                    }
                }
            }
            .padding(.vertical, 6)
            .accessibilityIdentifier("archivePeriodChips")
        }
    }

    private func periodChip(_ chip: ArchivePeriodChip) -> some View {
        Button {
            onSelectPeriod?(chip.label)
        } label: {
            Text(chip.isCurrent ? "\(chip.label) ✕" : chip.label)
                .foregroundStyle(chip.isCurrent ? palette.command : palette.ink)
                .scaledFont(size: 13, design: .monospaced)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .background(chip.isCurrent ? palette.select : palette.surfaceRaised)
                .clipShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(chip.isCurrent ? "\(chip.label), 걸림. 누르면 풂" : chip.label)
        .accessibilityAddTraits(chip.isCurrent ? .isSelected : [])
    }

    private func mobileListRow(_ item: ArchiveItemRow) -> some View {
        HStack(alignment: .center, spacing: 0) {
            Button {
                onTogglePick?(item.number)
            } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(item.isPicked ? palette.prompt : Color.clear)
                        .frame(width: 20, height: 20)
                        .overlay(
                            RoundedRectangle(cornerRadius: 3)
                                .stroke(item.isPicked ? palette.prompt : palette.line, lineWidth: 1.5)
                        )
                    if item.isPicked {
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(palette.surface)
                    }
                }
                .frame(width: 44, height: 56)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(item.isPicked ? "선택 해제" : "고르기"): \(item.title)")
            .accessibilityIdentifier("archiveCheck_\(item.number)")

            HStack(alignment: .center, spacing: 8) {
                Text(item.isPicked ? "▸\(item.number)" : "\(item.number)")
                    .scaledFont(size: 14, weight: .bold, design: .monospaced)
                    .foregroundStyle(item.isPicked ? palette.command : palette.inkMuted)
                    .frame(minWidth: 36, alignment: .trailing)

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .scaledFont(size: 14, design: .monospaced)
                        .foregroundStyle(palette.ink)
                        .lineLimit(1)
                        .truncationMode(.tail)

                    rowMetaLine(item)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 6)
            .padding(.trailing, 8)
            .frame(minHeight: 56)
            // ARC-011 규칙 5: 모바일 보관함은 줄을 누르면 열고, 왼쪽 선택 칸으로 고른다.
            .contentShape(Rectangle())
            .onTapGesture { onOpenItem?(item.number) }
            .accessibilityAddTraits(onOpenItem == nil ? [] : .isButton)
            .accessibilityHint(onOpenItem == nil ? "" : "자세히 보기")
            .accessibilityIdentifier("archiveOpen_\(item.number)")
        }
        .background(item.isPicked ? palette.select : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: 3))
        .accessibilityIdentifier("archiveItem_\(item.number)")
    }

    private func rowMetaLine(_ item: ArchiveItemRow) -> some View {
        HStack(spacing: 0) {
            if !item.meta.isEmpty {
                Text(item.meta)
                    .foregroundStyle(palette.inkMuted)
            }
            if let summary = item.summary, item.summaryIsWarning {
                Text(item.meta.isEmpty ? summary : " · \(summary)")
                    .foregroundStyle(palette.notice)
            } else if let summary = item.summary, summary.hasPrefix("· 요약 생성 중") {
                Text(item.meta.isEmpty ? "요약 생성 중" : " · 요약 생성 중")
                    .foregroundStyle(palette.inkMuted)
            } else if !item.tags.isEmpty {
                Text(" · " + item.tags.map { "#\($0)" }.joined(separator: " "))
                    .foregroundStyle(palette.inkMuted)
            }
        }
        .scaledFont(size: 12, design: .monospaced)
        .lineLimit(1)
        .truncationMode(.tail)
    }
}
