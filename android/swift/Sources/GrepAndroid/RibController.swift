import GrepAndroidSupport
import RIBs
import RIBsAndroid

/// JNI 진입점이 부르는 RIB 트리 하나. 전체 앱(`GrepAppController`)과 피처별 단독 실행(`FeatureDemoController`)이 따른다.
@MainActor
public protocol RibController: AnyObject {
    func start()
    func stop()
    /// 루트 화면 트리(JSON). 단독 실행 앱의 이벤트만 싣는다. 피처 화면은 앱 채널로 간다.
    var encodedTree: String { get }
}

/// 렌더러와 루트 화면 호스트 묶음. 두 컨트롤러가 함께 쓴다.
@MainActor
package struct RenderStack {
    package let renderer: AndroidRenderer
    package let host: AndroidViewHost<HostRootScreen>

    package init(sink: @escaping (String) -> Void) {
        renderer = AndroidRenderer(sink: sink)
        host = AndroidViewHost(renderer: renderer)
    }
}
