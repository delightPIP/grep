#if os(Android)
import Android
import GrepAndroid
import GrepAppRoot
import GrepCore
import RIBsAndroid
import RIBsChannel

// Kotlin `com.unwrap.grep.core.SwiftBridge`(`:bridge` 모듈)와 짝을 이루는 JNI 진입점.
// 피처 화면의 상태와 입력은 앱 채널(`nativeChannelReceive`/`onChannelMessage`, 라이브러리 ADR-0037)로 오간다.
// 플랫폼 포트는 아직 swift-java 핸들(`*Handle.swift`)로 오간다(#364, 포트 단계에서 채널로 옮긴다).
// 문자열은 모두 UTF-8 byte[]로 주고받는다. 모든 진입점은 Android 메인 스레드에서 불린다고 가정한다.

public typealias Env = UnsafeMutablePointer<JNIEnv?>

private let bridgeClassName = "com/unwrap/grep/core/SwiftBridge"

@MainActor private var renderTarget: RenderTarget?
nonisolated(unsafe) private var javaVM: UnsafeMutablePointer<JavaVM?>?

private struct RenderTarget: @unchecked Sendable {
    let bridgeClass: jclass
    let onRender: jmethodID
    let onChannelMessage: jmethodID
}

@_cdecl("JNI_OnLoad")
public func JNI_OnLoad(vm: UnsafeMutablePointer<JavaVM?>, reserved: UnsafeMutableRawPointer?) -> jint {
    javaVM = vm
    return jint(JNI_VERSION_1_6)
}

@_cdecl("Java_com_unwrap_grep_core_SwiftBridge_nativeAttachMainLooper")
public func nativeAttachMainLooper(env: Env, thiz: jobject) -> jboolean {
    MainActor.assumeIsolated { AndroidMainLooper.attach() } ? jboolean(JNI_TRUE) : jboolean(JNI_FALSE)
}

@_cdecl("Java_com_unwrap_grep_core_SwiftBridge_nativeIsMainQueueDraining")
public func nativeIsMainQueueDraining(env: Env, thiz: jobject) -> jboolean {
    MainActor.assumeIsolated { AndroidMainLooper.isMainQueueDraining } ? jboolean(JNI_TRUE) : jboolean(JNI_FALSE)
}

@_cdecl("Java_com_unwrap_grep_core_SwiftBridge_nativeStart")
public func nativeStart(env: Env, thiz: jobject) {
    start(env) { channel in
        guard let authService, let httpTransport, let clipboardPort, let filePort, let historyStore else {
            preconditionFailure("All platform ports must be installed before SwiftBridge.start")
        }
        let platform = PlatformServices(
            authService: authService,
            httpTransport: httpTransport,
            clipboard: clipboardPort,
            files: filePort,
            historyStore: historyStore,
            shareFailures: shareFailureInbox ?? EmptyShareFailureInbox()
        )
        return GrepAppController(platform: platform, channelScreens: AppChannelScreens.make(channel), sink: sendToKotlin)
    }
}

/// 피처 하나만 띄운다. `feature`는 `DemoFeature`, `scenario`는 각 피처 시나리오의 원시값(UTF-8).
@_cdecl("Java_com_unwrap_grep_core_SwiftBridge_nativeStartDemo")
public func nativeStartDemo(env: Env, thiz: jobject, feature: jbyteArray, scenario: jbyteArray?) {
    let name = string(env, from: feature)
    let scenarioName = scenario.map { string(env, from: $0) } ?? "initial"
    guard let demo = DemoFeature(rawValue: name) else { preconditionFailure("Unknown demo feature: \(name)") }
    start(env) { channel in
        FeatureDemoController(
            feature: demo,
            scenarioName: scenarioName,
            channelScreens: AppChannelScreens.make(channel),
            sink: sendToKotlin
        )
    }
}

private func start(_ env: Env, makeController: @MainActor (Channel) -> any RibController) {
    let target = makeRenderTarget(env)
    MainActor.assumeIsolated {
        precondition(controller == nil, "SwiftBridge.start called twice without stop")
        renderTarget = target
        let channel = Channel(host: KotlinChannelHost())
        appChannel = channel
        let app = makeController(channel)
        controller = app
        app.start()
    }
}

@_cdecl("Java_com_unwrap_grep_core_SwiftBridge_nativeStop")
public func nativeStop(env: Env, thiz: jobject) {
    let target = MainActor.assumeIsolated { () -> RenderTarget? in
        controller?.stop()
        controller = nil
        appChannel = nil
        defer { renderTarget = nil }
        return renderTarget
    }
    if let target { env.pointee!.pointee.DeleteGlobalRef(env, target.bridgeClass) }
}

/// 앱 채널의 호스트 → 코어 메시지(라이브러리 ADR-0037). 멈춘 뒤 늦게 온 메시지는 버린다.
@_cdecl("Java_com_unwrap_grep_core_SwiftBridge_nativeChannelReceive")
public func nativeChannelReceive(env: Env, thiz: jobject, message: jbyteArray) {
    let text = string(env, from: message)
    MainActor.assumeIsolated {
        guard let channel = appChannel else { return }
        do {
            try channel.receive(text)
        } catch {
            // 보내는 쪽은 이 앱의 Kotlin(AppChannel.kt)뿐이라 형식 오류는 계약 위반이다.
            preconditionFailure("RIBsChannel: \(error) — \(text)")
        }
    }
}

// MARK: - Kotlin 호출

private func makeRenderTarget(_ env: Env) -> RenderTarget {
    let jni = env.pointee!.pointee
    guard let localClass = jni.FindClass(env, bridgeClassName) else {
        preconditionFailure("JNI class not found: \(bridgeClassName)")
    }
    defer { jni.DeleteLocalRef(env, localClass) }
    guard let method = jni.GetStaticMethodID(env, localClass, "onRender", "([B)V"),
          let channelMethod = jni.GetStaticMethodID(env, localClass, "onChannelMessage", "([B)V"),
          let globalClass = jni.NewGlobalRef(env, localClass)
    else { preconditionFailure("JNI method not found on \(bridgeClassName)") }
    return RenderTarget(bridgeClass: globalClass, onRender: method, onChannelMessage: channelMethod)
}

@MainActor
private func sendToKotlin(_ tree: String) {
    guard let target = renderTarget, let env = currentEnv() else { return }
    guard let bytes = byteArray(env, from: tree) else { return }
    defer { env.pointee!.pointee.DeleteLocalRef(env, bytes) }
    var argument = jvalue(l: bytes)
    env.pointee!.pointee.CallStaticVoidMethodA(env, target.bridgeClass, target.onRender, &argument)
    if env.pointee!.pointee.ExceptionCheck(env) == jboolean(JNI_TRUE) {
        env.pointee!.pointee.ExceptionDescribe(env)
        preconditionFailure("SwiftBridge.onRender threw")
    }
}

/// 앱 채널의 코어 → 호스트 끝. Kotlin `SwiftBridge.onChannelMessage(byte[])`를 부른다.
@MainActor
private final class KotlinChannelHost: ChannelHost {
    func send(_ message: String) {
        guard let target = renderTarget, let env = currentEnv() else { return }
        guard let bytes = byteArray(env, from: message) else { return }
        defer { env.pointee!.pointee.DeleteLocalRef(env, bytes) }
        var argument = jvalue(l: bytes)
        env.pointee!.pointee.CallStaticVoidMethodA(env, target.bridgeClass, target.onChannelMessage, &argument)
        if env.pointee!.pointee.ExceptionCheck(env) == jboolean(JNI_TRUE) {
            env.pointee!.pointee.ExceptionDescribe(env)
            preconditionFailure("SwiftBridge.onChannelMessage threw")
        }
    }
}

private func currentEnv() -> Env? {
    guard let vm = javaVM else { return nil }
    var raw: UnsafeMutableRawPointer?
    guard vm.pointee!.pointee.GetEnv(vm, &raw, jint(JNI_VERSION_1_6)) == JNI_OK, let raw else { return nil }
    return raw.assumingMemoryBound(to: JNIEnv?.self)
}

// MARK: - UTF-8 변환

private func string(_ env: Env, from array: jbyteArray) -> String {
    let jni = env.pointee!.pointee
    let count = Int(jni.GetArrayLength(env, array))
    var bytes = [UInt8](repeating: 0, count: count)
    bytes.withUnsafeMutableBufferPointer { buffer in
        buffer.baseAddress.map {
            jni.GetByteArrayRegion(env, array, 0, jsize(count), UnsafeMutableRawPointer($0).assumingMemoryBound(to: jbyte.self))
        }
    }
    return String(decoding: bytes, as: UTF8.self)
}

private func byteArray(_ env: Env, from text: String) -> jbyteArray? {
    let jni = env.pointee!.pointee
    let bytes = Array(text.utf8)
    guard let array = jni.NewByteArray(env, jsize(bytes.count)) else { return nil }
    bytes.withUnsafeBufferPointer { buffer in
        buffer.baseAddress.map {
            jni.SetByteArrayRegion(env, array, 0, jsize(bytes.count), UnsafeRawPointer($0).assumingMemoryBound(to: jbyte.self))
        }
    }
    return array
}
#endif
