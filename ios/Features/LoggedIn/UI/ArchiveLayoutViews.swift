import SwiftUI

// 보관함 첫 화면 찾기 칸, 들어간 화면 머리, 이미지 격자(ARC-007 규칙 13, 시안 10). 웹 `web/features/archive/`와 같다.

/// 첫 화면 찾기 칸. 엔터로 그 낱말의 `찾기` 결과를 보관함에 띄운다(저장한 찾기와 같은 거르기, ARC-012).
struct ArchiveSearchField: View {
    let palette: LoggedInPalette
    let onSearch: (String) -> Void

    @State private var text = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Text("찾기")
                .scaledFont(size: 13, design: .monospaced)
                .foregroundStyle(palette.inkMuted)
            TextField("낱말 또는 #태그, 엔터", text: $text)
                .scaledFont(size: 14, design: .monospaced)
                .foregroundStyle(palette.ink)
                .plainTextInput()
                .submitLabel(.search)
                .focused($isFocused)
                .onSubmit { onSearch(text) }
                .accessibilityLabel("보관함에서 찾기")
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 44)
        // 칸 안 빈 곳을 눌러도 입력에 초점이 가게(U10-A-04).
        .contentShape(Rectangle())
        .onTapGesture { isFocused = true }
        .background(palette.surfaceRaised)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .accessibilityIdentifier("archiveSearchField")
    }
}

/// 들어간 화면 머리 `‹ 보관함 / <조건> N건`. `‹ 보관함`은 걸린 날짜와 조건을 모두 풀고 첫 화면으로 돌아간다.
/// 찾기 결과면 줄 끝에 `이 찾기 저장`·`저장한 찾기`·`지우기` 가운데 하나를 둔다(ARC-012 규칙 10·11).
struct ArchiveEnteredHead: View {
    let title: String
    let count: Int?
    let savedSearchControl: ArchiveSavedSearchControl?
    let palette: LoggedInPalette
    let onBack: () -> Void
    let onSaveSearch: () -> Void
    let onDeleteSearch: () -> Void

    var body: some View {
        // 검색어가 길거나 글자가 커서 한 줄에 다 못 들어가면 저장한 찾기 칸을 아랫줄로 내린다.
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                titleLine
                Spacer(minLength: 0)
                savedSearchView
            }
            VStack(alignment: .leading, spacing: 4) {
                titleLine
                savedSearchView
            }
        }
        .scaledFont(size: 14, design: .monospaced)
    }

    private var titleLine: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Button(action: onBack) {
                Text("‹ 보관함")
                    .underline()
                    .foregroundStyle(palette.command)
                    .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("archiveBackHome")
            Text("/")
                .foregroundStyle(palette.inkMuted)
                .accessibilityHidden(true)
            Text(title)
                .bold()
                .foregroundStyle(palette.ink)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            if let count {
                Text("\(count)건")
                    .foregroundStyle(palette.inkMuted)
            }
        }
    }

    @ViewBuilder
    private var savedSearchView: some View {
        switch savedSearchControl {
        case .save:
            GrepUIButton("이 찾기 저장", kind: .secondary, size: .md, action: onSaveSearch)
                .accessibilityIdentifier("archiveSaveSearch")
        case .saved:
            Text("저장한 찾기")
                .foregroundStyle(palette.inkMuted)
                .accessibilityIdentifier("archiveSavedSearch")
        case .delete:
            GrepUIButton("지우기", kind: .danger, size: .md, action: onDeleteSearch)
                .accessibilityLabel("저장한 찾기 지우기")
                .accessibilityIdentifier("archiveDeleteSearch")
        case nil:
            EmptyView()
        }
    }
}

/// 형식 이미지 묶음의 격자(3열). 칸 제목을 누르면 열고, 체크하면 고른다(ARC-011 규칙 13과 같은 명령).
struct ArchiveImageGrid: View {
    let items: [ArchiveItemRow]
    let palette: LoggedInPalette
    let onTogglePick: ((Int) -> Void)?
    let onOpenItem: ((Int) -> Void)?
    var onThumbnailFailed: (() -> Void)? = nil

    private static let gridTagLimit = 3
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
            ForEach(items) { item in
                cell(item)
            }
        }
        .accessibilityIdentifier("archiveImageGrid")
    }

    private func cell(_ item: ArchiveItemRow) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ArchiveThumb(
                url: item.previewUrl, title: item.title, isPicked: item.isPicked, palette: palette, onFailed: onThumbnailFailed
            )
                .overlay(alignment: .topTrailing) { checkBox(item) }
            Button {
                onOpenItem?(item.number)
            } label: {
                HStack(spacing: 4) {
                    Text("\(item.number)")
                        .bold()
                        .foregroundStyle(palette.command)
                    Text(item.title)
                        .foregroundStyle(palette.ink)
                        .lineLimit(1)
                }
                .scaledFont(size: 12, design: .monospaced)
                .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(onOpenItem == nil)
            .accessibilityLabel("\(item.number) \(item.title) 열기")
            .accessibilityIdentifier("archiveOpen_\(item.number)")
            // 처리 상태와 태그(앞 3개, U8-B2-05, 웹과 같음).
            if let status = item.statusLabel {
                Text(status)
                    .scaledFont(size: 11, design: .monospaced)
                    .foregroundStyle(item.summaryIsWarning ? palette.notice : palette.inkMuted)
                    .lineLimit(1)
            }
            if !item.tags.isEmpty {
                Text(item.tags.prefix(Self.gridTagLimit).map { "#\($0)" }.joined(separator: " "))
                    .scaledFont(size: 11, design: .monospaced)
                    .foregroundStyle(palette.inkMuted)
                    .lineLimit(1)
            }
        }
    }

    private func checkBox(_ item: ArchiveItemRow) -> some View {
        Button {
            onTogglePick?(item.number)
        } label: {
            RoundedRectangle(cornerRadius: 3)
                .fill(item.isPicked ? palette.prompt : palette.surface.opacity(0.8))
                .frame(width: 20, height: 20)
                .overlay(
                    RoundedRectangle(cornerRadius: 3)
                        .stroke(item.isPicked ? palette.prompt : palette.line, lineWidth: 1.5)
                )
                .overlay {
                    if item.isPicked {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(palette.surface)
                    }
                }
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.isPicked ? "고르기 빼기 \(item.number)" : "고르기 \(item.number)")
        .accessibilityAddTraits(item.isPicked ? .isSelected : [])
    }
}

/// 칸 그림. 목록의 미리보기 서명 URL(10분, #305)을 보이는 칸에서만 불러온다.
/// 주소가 없거나 못 불러오면(만료, 못 그리는 형식) `이미지` 자리표시를 둔다. 다시 열면 core가 새 주소를 받는다.
private struct ArchiveThumb: View {
    let url: String?
    let title: String
    let isPicked: Bool
    let palette: LoggedInPalette
    /// 주소가 있는데 못 그렸다(만료 등). core에 알려 새 주소를 받는다(U16-A-14). core가 한 번만 다시 받는다.
    var onFailed: (() -> Void)? = nil

    var body: some View {
        Color.clear
            .aspectRatio(4 / 3, contentMode: .fit)
            .overlay { content }
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .stroke(isPicked ? palette.command : palette.line, lineWidth: 1)
            )
    }

    @ViewBuilder
    private var content: some View {
        if let url = url.flatMap(URL.init(string:)) {
            AsyncImage(url: url) { phase in
                if let image = phase.image {
                    image
                        .resizable()
                        .scaledToFill()
                        .accessibilityLabel("\(title) 미리보기")
                } else if case .failure = phase {
                    placeholder.onAppear { onFailed?() }
                } else {
                    placeholder
                }
            }
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        Text("이미지")
            .scaledFont(size: 12, design: .monospaced)
            .foregroundStyle(palette.inkMuted)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(palette.bg)
            .accessibilityHidden(true)
    }
}
