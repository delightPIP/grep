@testable import FeatureLoggedInUI
import SwiftUI
import Testing
import UIKit

/// 확인 시트가 떠 있으면 VoiceOver가 뒤쪽 버튼에 닿지 않는다(U12-A-08).
@MainActor
struct GrepBottomSheetAccessibilityTests {
    private func sheet(onCancel: @escaping () -> Void = {}) -> some View {
        ZStack {
            Button("뒤쪽 버튼") {}
            GrepBottomSheet(
                title: "로그아웃? 이 기기", lines: ["이 기기의 터미널 기록도 지움"], primaryLabel: "로그아웃",
                primaryKind: .danger, cancelLabel: "취소", onPrimary: {}, onCancel: onCancel
            )
        }
    }

    private func host(_ view: some View) -> UIWindow {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = UIHostingController(rootView: view)
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        return window
    }

    private func modalElement(in root: NSObject) -> NSObject? {
        if root.accessibilityViewIsModal { return root }
        let elements = (root.accessibilityElements ?? []).compactMap { $0 as? NSObject }
        let children = elements + ((root as? UIView)?.subviews ?? [])
        return children.lazy.compactMap { modalElement(in: $0) }.first
    }

    @Test func 확인시트가떠있을때_접근성트리를보면_시트가모달인지() {
        // given / when
        let window = host(sheet())

        // then
        #expect(modalElement(in: window) != nil)
    }

    @Test func 확인시트가떠있을때_VoiceOver로빠져나가면_취소를부르는지() {
        // given
        var cancelled = 0
        let window = host(sheet(onCancel: { cancelled += 1 }))

        // when
        let handled = modalElement(in: window)?.accessibilityPerformEscape()

        // then
        #expect(handled == true)
        #expect(cancelled == 1)
    }
}
