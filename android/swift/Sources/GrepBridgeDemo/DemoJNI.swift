#if os(Android)
import Android
import GrepBridge

// Kotlin `com.unwrap.grep.core.demo.SwiftDemoBridge`(`:bridge-demo` 모듈)와 짝을 이루는 JNI 진입점.
// 시작만 다르고, 멈추기와 앱 채널은 전체 앱과 같은 `SwiftBridge` 진입점(`GrepBridge/JNI.swift`)을 쓴다.

/// 피처 하나만 띄운다. `feature`는 `DemoFeature`, `scenario`는 각 피처 시나리오의 원시값(UTF-8).
@_cdecl("Java_com_unwrap_grep_core_demo_SwiftDemoBridge_nativeStart")
public func nativeStartDemo(env: Env, thiz: jobject, feature: jbyteArray, scenario: jbyteArray?) {
    let name = string(env, from: feature)
    let scenarioName = scenario.map { string(env, from: $0) } ?? "initial"
    guard let demo = DemoFeature(rawValue: name) else { preconditionFailure("Unknown demo feature: \(name)") }
    startController(env) { channel, sink in
        FeatureDemoController(
            feature: demo,
            scenarioName: scenarioName,
            channelScreens: AppChannelScreens.make(channel),
            sink: sink
        )
    }
}
#endif
