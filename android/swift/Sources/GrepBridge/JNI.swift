#if os(Android)
import Android
import Foundation
import GrepAndroid
import GrepAppRoot
import GrepCore
import RIBsAndroid
import RIBsChannel

// Kotlin `com.unwrap.grep.core.SwiftBridge`(`:bridge` 모듈)와 짝을 이루는 JNI 진입점.
// 피처 화면의 상태·입력과 플랫폼 포트 호출은 앱 채널(`nativeChannelReceive`/`onChannelMessage`, 라이브러리 ADR-0037·0043)로 오간다.
// 공유 저장은 화면 없는 채널 세션(`nativeShareSave`/`onShareChannelMessage`)을 따로 연다(ADR-0026).
// 문자열은 모두 UTF-8 byte[]로 주고받는다. 모든 진입점은 Android 메인 스레드에서 불린다고 가정한다.

public typealias Env = UnsafeMutablePointer<JNIEnv?>

private let bridgeClassName = "com/unwrap/grep/core/SwiftBridge"

@MainActor private var renderTarget: RenderTarget?
@MainActor private var shareTarget: ShareTarget?
@MainActor private var shareSessions: [Int64: ShareSession] = [:]
nonisolated(unsafe) private var javaVM: UnsafeMutablePointer<JavaVM?>?

private struct RenderTarget: @unchecked Sendable {
    let bridgeClass: jclass
    let onRender: jmethodID
    let onChannelMessage: jmethodID
}

private struct ShareTarget: @unchecked Sendable {
    let bridgeClass: jclass
    let onShareChannelMessage: jmethodID
    let onShareSaveResult: jmethodID
}

/// 공유 저장 한 건의 화면 없는 채널 세션.
@MainActor
private final class ShareSession {
    let channel: Channel
    var task: Task<Void, Never>?

    init(channel: Channel) {
        self.channel = channel
    }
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
        GrepAppController(
            platform: ChannelPorts.platform(on: channel),
            channelScreens: AppChannelScreens.make(channel),
            sink: sendToKotlin
        )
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

// MARK: - 공유 저장 세션

/// 공유로 받은 자료 한 건을 저장한다(#220). 끝나면 `onShareSaveResult`로 `ShareSaveEncoder` JSON을 보낸다.
@_cdecl("Java_com_unwrap_grep_core_SwiftBridge_nativeShareSave")
public func nativeShareSave(
    env: Env,
    thiz: jobject,
    sessionID: jlong,
    kind: jbyteArray,
    value: jbyteArray,
    fileName: jbyteArray,
    fileSize: jlong,
    idempotencyKey: jbyteArray
) {
    let id = Int64(sessionID)
    let request = ChannelPorts.shareRequest(
        kind: string(env, from: kind),
        value: string(env, from: value),
        fileName: string(env, from: fileName),
        fileSize: Int64(fileSize)
    )
    let key = UUID(uuidString: string(env, from: idempotencyKey)) ?? UUID()
    let target = MainActor.assumeIsolated { shareTarget } ?? makeShareTarget(env)
    MainActor.assumeIsolated {
        shareTarget = target
        let session = ShareSession(channel: Channel(host: KotlinShareHost(sessionID: id)))
        shareSessions[id] = session
        // 모르는 종류면 다시 시도하게 둔다.
        guard let request else { return finishShare(id, .retryable(.serverError)) }
        let saver = ChannelPorts.shareSaver(on: session.channel)
        session.task = Task { @MainActor in
            let outcome = await saver.save(request, idempotencyKey: key)
            guard !Task.isCancelled else { return }
            finishShare(id, outcome)
        }
    }
}

/// 공유 세션 채널의 호스트 → 코어 메시지. 끝난 세션 것이면 버린다.
@_cdecl("Java_com_unwrap_grep_core_SwiftBridge_nativeShareChannelReceive")
public func nativeShareChannelReceive(env: Env, thiz: jobject, sessionID: jlong, message: jbyteArray) {
    let text = string(env, from: message)
    MainActor.assumeIsolated {
        guard let session = shareSessions[Int64(sessionID)] else { return }
        do {
            try session.channel.receive(text)
        } catch {
            preconditionFailure("RIBsChannel: \(error) — \(text)")
        }
    }
}

/// Kotlin이 공유 저장을 그만뒀다(작업 취소). 결과를 보내지 않는다.
@_cdecl("Java_com_unwrap_grep_core_SwiftBridge_nativeShareStop")
public func nativeShareStop(env: Env, thiz: jobject, sessionID: jlong) {
    MainActor.assumeIsolated {
        shareSessions.removeValue(forKey: Int64(sessionID))?.task?.cancel()
    }
}

@MainActor
private func finishShare(_ id: Int64, _ outcome: ShareSaveOutcome) {
    guard shareSessions.removeValue(forKey: id) != nil else { return }
    callShareTarget(id, ShareSaveEncoder.encode(outcome)) { $0.onShareSaveResult }
}

/// 공유 세션 채널의 코어 → 호스트 끝. Kotlin `SwiftBridge.onShareChannelMessage(long, byte[])`를 부른다.
@MainActor
private final class KotlinShareHost: ChannelHost {
    private let sessionID: Int64

    init(sessionID: Int64) {
        self.sessionID = sessionID
    }

    func send(_ message: String) {
        callShareTarget(sessionID, message) { $0.onShareChannelMessage }
    }
}

@MainActor
private func callShareTarget(_ id: Int64, _ text: String, method: (ShareTarget) -> jmethodID) {
    guard let target = shareTarget, let env = currentEnv() else { return }
    guard let bytes = byteArray(env, from: text) else { return }
    defer { env.pointee!.pointee.DeleteLocalRef(env, bytes) }
    var arguments = [jvalue(j: jlong(id)), jvalue(l: bytes)]
    env.pointee!.pointee.CallStaticVoidMethodA(env, target.bridgeClass, method(target), &arguments)
    if env.pointee!.pointee.ExceptionCheck(env) == jboolean(JNI_TRUE) {
        env.pointee!.pointee.ExceptionDescribe(env)
        preconditionFailure("SwiftBridge share callback threw")
    }
}

private func makeShareTarget(_ env: Env) -> ShareTarget {
    let jni = env.pointee!.pointee
    guard let localClass = jni.FindClass(env, bridgeClassName) else {
        preconditionFailure("JNI class not found: \(bridgeClassName)")
    }
    defer { jni.DeleteLocalRef(env, localClass) }
    guard let message = jni.GetStaticMethodID(env, localClass, "onShareChannelMessage", "(J[B)V"),
          let result = jni.GetStaticMethodID(env, localClass, "onShareSaveResult", "(J[B)V"),
          let globalClass = jni.NewGlobalRef(env, localClass)
    else { preconditionFailure("JNI share method not found on \(bridgeClassName)") }
    return ShareTarget(bridgeClass: globalClass, onShareChannelMessage: message, onShareSaveResult: result)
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
