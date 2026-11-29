import AppKit
import SwiftUI

/// 두더지 그림 위 손잡이(DSK-001 규칙 4, DSK-003 규칙 1). 끌면 창을 옮기고, 움직이지 않고 떼면 누르기다.
/// SwiftUI 제스처는 `performDrag`가 마우스 떼기를 가져가 끝나지 않을 수 있어 AppKit으로 받는다.
struct MoleGrabArea: NSViewRepresentable {
    let onPress: () -> Void

    func makeNSView(context: Context) -> GrabView {
        let view = GrabView()
        view.onPress = onPress
        return view
    }

    func updateNSView(_ view: GrabView, context: Context) {
        view.onPress = onPress
    }

    final class GrabView: NSView {
        /// 이만큼 움직이면 누르기가 아니라 끌기다(pt).
        static let dragThreshold: CGFloat = 3

        var onPress: (() -> Void)?
        private var mouseDown: NSEvent?

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseDown(with event: NSEvent) {
            mouseDown = event
        }

        override func mouseDragged(with event: NSEvent) {
            guard let down = mouseDown else { return }
            let dx = event.locationInWindow.x - down.locationInWindow.x
            let dy = event.locationInWindow.y - down.locationInWindow.y
            guard hypot(dx, dy) >= Self.dragThreshold else { return }
            mouseDown = nil
            // 창 서버가 끌기를 맡는다. 돌아오면 마우스는 이미 떼어져 있다.
            window?.performDrag(with: down)
        }

        override func mouseUp(with event: NSEvent) {
            guard mouseDown != nil else { return }
            mouseDown = nil
            onPress?()
        }
    }
}

/// 비활성 패널에서도 첫 클릭에 카드 버튼이 눌리게 한다.
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
