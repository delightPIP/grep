import SwiftUI

// MARK: - Line Menu (#215, 시안 M3 `MobileSearch` 줄 메뉴 · M9 `MobileSheets` 묶음 이름)
// 메뉴 동작은 친 명령과 같은 명령으로 보내 터미널 기록에 같은 줄로 남긴다(MOB-002 규칙 3).

/// 줄 메뉴 한 칸. `picksFirst`이면 그 줄을 먼저 고른 뒤 `command`를 보낸다(`이것만 넘기기`).
struct TerminalLineMenuItem: Equatable, Sendable {
    let label: String
    let command: String
    let isDestructive: Bool
    let picksFirst: Bool

    init(label: String, command: String, isDestructive: Bool, picksFirst: Bool = false) {
        self.label = label
        self.command = command
        self.isDestructive = isDestructive
        self.picksFirst = picksFirst
    }
}

/// 목록 줄의 메뉴 항목(시안 M3). core에 한 건만 넘기는 명령이 없어 `이것만 넘기기`는 그 줄을 고른 뒤 `넘기기`를 보낸다.
/// 다른 자료가 골라져 있으면 그 선택을 지우지 않으려고 뺀다(MOB-002 규칙 7, Android와 같음).
enum TerminalLineMenu {
    static func items(for row: TerminalItemRow, pickedNumbers: Set<Int>) -> [TerminalLineMenuItem] {
        var items = [
            TerminalLineMenuItem(label: "열기", command: "열기 \(row.number)", isDestructive: false),
            row.isPicked
                ? TerminalLineMenuItem(label: "빼기", command: "고르기 빼기 \(row.number)", isDestructive: false)
                : TerminalLineMenuItem(label: "고르기", command: "고르기 \(row.number)", isDestructive: false),
        ]
        if pickedNumbers.subtracting([row.number]).isEmpty {
            items.append(TerminalLineMenuItem(label: "이것만 넘기기", command: "넘기기", isDestructive: false, picksFirst: !row.isPicked))
        }
        items.append(TerminalLineMenuItem(label: "버리기", command: "버리기 \(row.number)", isDestructive: true))
        return items
    }

    /// 시트 머리 둘째 줄 `131번 · <출처 · 저장 시각>`.
    static func meta(for row: TerminalItemRow) -> String {
        row.meta.isEmpty ? "\(row.number)번" : "\(row.number)번 · \(row.meta)"
    }
}

/// 줄 메뉴 시트. 항목을 누르면 그 명령을 보내고 닫는다.
struct TerminalLineMenuSheet: View {
    let row: TerminalItemRow
    let pickedNumbers: Set<Int>
    let palette: TerminalPalette
    let onSubmit: (String) -> Void
    /// 그 줄을 고른 뒤 이어 보낼 명령. `고르기`가 선택에 들어온 것을 본 뒤 보낸다.
    let onPickThen: (TerminalPickFollowUp) -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(row.title)
                    .font(.system(size: 15, weight: .bold, design: .monospaced))
                    .foregroundStyle(palette.ink)
                    .lineLimit(2)
                Text(TerminalLineMenu.meta(for: row))
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(palette.inkMuted)
                    .lineLimit(1)
            }
            .padding(.bottom, 4)
            .accessibilityElement(children: .combine)

            ForEach(TerminalLineMenu.items(for: row, pickedNumbers: pickedNumbers), id: \.command) { item in
                Button {
                    onClose()
                    if item.picksFirst {
                        onPickThen(TerminalPickFollowUp(number: row.number, command: item.command))
                        onSubmit("고르기 \(row.number)")
                    } else {
                        onSubmit(item.command)
                    }
                } label: {
                    Text(item.label)
                        .font(.system(size: 15, weight: .bold, design: .monospaced))
                        .foregroundStyle(item.isDestructive ? palette.danger : palette.command)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            Button(action: onClose) {
                Text("취소")
                    .font(.system(size: 15, design: .monospaced))
                    .foregroundStyle(palette.inkMuted)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surfaceRaised)
        .presentationDetents([.height(350)])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }
}

/// 고른 자료를 묶음에 넣는 시트(시안 M9 ①). 이름을 넣고 `넣기`를 누르면 `묶음 <이름>`을 보낸다.
/// 이름 규칙(ARC-003)은 core가 검사하고, 어기면 터미널에 `✗ 묶음 이름: …`이 뜬다.
struct TerminalBundleNameSheet: View {
    let count: Int
    let palette: TerminalPalette
    let onSubmit: (String) -> Void
    let onClose: () -> Void

    @State private var name = ""
    @FocusState private var isNameFocused: Bool

    /// 넣은 이름으로 보낼 명령. 비었으면 nil.
    static func command(for name: String) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : "묶음 \(trimmed)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("묶음에 넣기 · \(count)건")
                .font(.system(size: 15, weight: .bold, design: .monospaced))
                .foregroundStyle(palette.ink)
                .accessibilityAddTraits(.isHeader)
            Text("새 묶음 이름 (띄어쓰기 없이 1~20자)")
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(palette.inkMuted)
            TextField("", text: $name)
                .font(.system(size: 16, design: .monospaced))
                .foregroundStyle(palette.ink)
                .plainTextInput()
                .submitLabel(.done)
                .focused($isNameFocused)
                .onSubmit(submit)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .focusesInputOnTap { isNameFocused = true }
                .background(palette.surface)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .accessibilityLabel("새 묶음 이름")
            HStack(spacing: 8) {
                Button(action: submit) {
                    Text("넣기")
                        .font(.system(size: 15, weight: .bold, design: .monospaced))
                        .foregroundStyle(palette.surface)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Self.command(for: name) == nil ? palette.inkMuted : palette.prompt)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(Self.command(for: name) == nil)
                Button(action: onClose) {
                    Text("취소")
                        .font(.system(size: 15, design: .monospaced))
                        .foregroundStyle(palette.ink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(palette.line, lineWidth: 1))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(20)
        .background(palette.surfaceRaised)
        .presentationDetents([.height(260)])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
        .onAppear { isNameFocused = true }
    }

    private func submit() {
        guard let command = Self.command(for: name) else { return }
        onClose()
        onSubmit(command)
    }
}
