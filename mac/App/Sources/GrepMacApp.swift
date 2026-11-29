import AppKit
import SwiftUI

/// 메뉴 막대 앱(ADR-0021). 창은 `MacAppDelegate`가 AppKit으로 만든다.
@main
struct GrepMacApp: App {
    @NSApplicationDelegateAdaptor(MacAppDelegate.self) private var delegate

    var body: some Scene {
        Settings { EmptyView() }
    }
}
