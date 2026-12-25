import Darwin
@testable import FeatureLoggedInUI
import SwiftUI
import Testing
import UIKit

/// SwiftUI는 시스템 접근성이 켜져 있을 때만 접근성 트리를 만든다. CI가 쓰는 새 시뮬레이터는 꺼져 있어 트리가 비므로,
/// 스위트가 도는 동안만 켜고 원래 값으로 되돌린다. 켜는 공개 API가 없어 KIF처럼 libAccessibility를 부른다(테스트 전용).
private struct SystemAccessibilityEnabledTrait: SuiteTrait, TestScoping {
    private typealias Getter = @convention(c) () -> Int32
    private typealias Setter = @convention(c) (Int32) -> Void

    func provideScope(
        for test: Test, testCase: Test.Case?, performing function: @Sendable () async throws -> Void
    ) async throws {
        let library = try #require(dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW))
        let isEnabled = unsafeBitCast(try #require(dlsym(library, "_AXSAutomationEnabled")), to: Getter.self)
        let setEnabled = unsafeBitCast(try #require(dlsym(library, "_AXSSetAutomationEnabled")), to: Setter.self)
        let original = isEnabled()
        setEnabled(1)
        defer { setEnabled(original) }
        try await function()
    }
}

/// 확인 시트가 떠 있으면 VoiceOver가 뒤쪽 버튼에 닿지 않는다(U12-A-08).
@Suite(SystemAccessibilityEnabledTrait())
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
