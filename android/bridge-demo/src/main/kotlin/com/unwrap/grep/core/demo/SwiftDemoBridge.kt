package com.unwrap.grep.core.demo

import com.unwrap.grep.core.SwiftBridge
import com.unwrap.grep.core.SwiftLibrary

/**
 * 피처 하나만 띄우는 단독 실행 앱의 시작점. Swift 쪽 짝은 `android/swift/Sources/GrepBridgeDemo/DemoJNI.swift`다.
 * 시작만 여기서 하고, 멈추기와 앱 채널은 전체 앱과 같은 [SwiftBridge]를 쓴다. [SwiftBridge]보다 먼저 쓴다.
 */
object SwiftDemoBridge {
    init {
        SwiftLibrary.name = "GrepBridgeDemo"
    }

    /** 피처 하나만 띄운다. 플랫폼 포트는 쓰지 않는다. */
    fun start(feature: String, scenario: String?, onRender: (String) -> Unit) {
        SwiftBridge.startWith(onRender) {
            nativeStart(feature.toByteArray(Charsets.UTF_8), scenario?.toByteArray(Charsets.UTF_8))
        }
    }

    private external fun nativeStart(feature: ByteArray, scenario: ByteArray?)
}
