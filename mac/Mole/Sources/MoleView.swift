import DesktopDomain
import FeatureTerminalUI
import GrepMacPlatform
import SwiftUI

/// 두더지 창 배치 값(Windows `card.rs`, `web/mole.html`과 같다).
public enum MoleLayout {
    public static let moleWidth: CGFloat = 130
    public static let cardWidth: CGFloat = 220
    public static let height: CGFloat = 110
    public static var windowSize: CGSize { CGSize(width: moleWidth + cardWidth, height: height) }
}

/// 두더지 창이 그릴 OS 쪽 상태: 카드를 열 쪽과 지금 틀 동작. 차례 번호가 바뀔 때만 동작을 다시 튼다.
@MainActor @Observable
final class MoleScene {
    var side: CardSide = .left
    private(set) var action: TerminalBurrowAction = .idle
    private(set) var seq = 0

    func play(_ next: TerminalBurrowAction) {
        action = next
        seq += 1
    }
}

/// 두더지 창 화면. 카드는 core가 준 것만 그린다(ADR-0020). 끌어 옮기기·놓기 받기는 `MolePanel`이 맡는다.
struct MoleView: View {
    let controller: MoleController
    let scene: MoleScene
    let onMolePressed: () -> Void
    let onMoleDragged: () -> Void
    let onDropTargeted: (Bool) -> Void
    let onDrop: ([NSItemProvider]) -> Bool

    var body: some View {
        HStack(alignment: .bottom, spacing: 0) {
            if scene.side == .right { mole }
            cardSlot
            if scene.side == .left { mole }
        }
        .frame(width: MoleLayout.windowSize.width, height: MoleLayout.height, alignment: .bottom)
        .onDrop(of: MoleDrop.types, isTargeted: Binding(get: { false }, set: onDropTargeted), perform: onDrop)
        .onChange(of: controller.card?.id) { _, _ in
            // ✗ 카드가 뜨면 두더지가 놀란다(웹 mole-screen과 같다).
            if controller.card?.tone == .error { scene.play(.error) }
        }
    }

    private var mole: some View {
        TerminalBurrowView(action: scene.action, seq: scene.seq, size: 48)
            .frame(width: 120)
            .padding(EdgeInsets(top: 0, leading: 5, bottom: 4, trailing: 5))
            .frame(width: MoleLayout.moleWidth, height: MoleLayout.height, alignment: .bottom)
            .contentShape(Rectangle())
            .onTapGesture(perform: onMolePressed)
            .gesture(DragGesture(minimumDistance: 3).onChanged { _ in onMoleDragged() })
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("그렙 두더지")
            .accessibilityHint("누르면 빠른 창을 열고 닫는다")
            .accessibilityAddTraits(.isButton)
    }

    private var cardSlot: some View {
        HStack {
            if scene.side == .left { Spacer(minLength: 0) }
            if let card = controller.card {
                MoleCardView(card: card, send: controller.send)
            }
            if scene.side == .right { Spacer(minLength: 0) }
        }
        .padding(EdgeInsets(top: 0, leading: 4, bottom: 8, trailing: 4))
        .frame(width: MoleLayout.cardWidth, height: MoleLayout.height, alignment: .bottom)
    }
}

/// 두더지 옆 카드(`web/mole.html` `.gt-desktop-mole-card`와 같은 색·글꼴).
private struct MoleCardView: View {
    let card: MoleCard
    let send: (MoleEvent) -> Void

    private static let background = Color(red: 28 / 255, green: 22 / 255, blue: 18 / 255).opacity(0.94)
    private static let border = Color(red: 0x6a / 255, green: 0x42 / 255, blue: 0x28 / 255)
    private static let ink = Color(red: 0xf4 / 255, green: 0xea / 255, blue: 0xd8 / 255)
    private static let muted = Color(red: 0xc9 / 255, green: 0xbc / 255, blue: 0xa6 / 255)
    private static let action = Color(red: 0xf2 / 255, green: 0xc8 / 255, blue: 0x6b / 255)
    private static let ok = Color(red: 0x9f / 255, green: 0xd8 / 255, blue: 0x9f / 255)
    private static let error = Color(red: 0xf2 / 255, green: 0x9b / 255, blue: 0x8f / 255)

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if card.pressOpensQuick {
                Button { send(.cardPressed(id: card.id)) } label: { text }
                    .buttonStyle(.plain)
            } else {
                text
            }
            if !card.buttons.isEmpty {
                HStack(spacing: 6) {
                    ForEach(Array(card.buttons.enumerated()), id: \.offset) { index, button in
                        Button(button.label) { send(.cardButtonPressed(id: card.id, index: index)) }
                            .buttonStyle(.plain)
                            .foregroundStyle(Self.action)
                            .padding(EdgeInsets(top: 1, leading: 8, bottom: 1, trailing: 8))
                            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Self.action, lineWidth: 1))
                    }
                }
                .padding(.top, 2)
            }
        }
        .font(.system(size: 11, design: .monospaced))
        .foregroundStyle(Self.ink)
        .padding(EdgeInsets(top: 6, leading: 10, bottom: 6, trailing: 10))
        .background(Self.background, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Self.border, lineWidth: 1))
        .shadow(color: .black.opacity(0.35), radius: 3, y: 2)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.updatesFrequently)
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(card.title).fontWeight(.bold).foregroundStyle(titleColor)
            ForEach(Array(card.detail.enumerated()), id: \.offset) { _, line in
                Text(line).foregroundStyle(Self.muted).lineLimit(1).truncationMode(.tail)
            }
        }
    }

    private var titleColor: Color {
        switch card.tone {
        case .ok: Self.ok
        case .error: Self.error
        case .info: Self.ink
        }
    }
}
