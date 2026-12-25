plugins {
    alias(libs.plugins.android.library)
    alias(libs.plugins.kotlin.compose)
}

// Swift 공유 코어 라이브러리(libGrepBridge.so)를 빌드해 이 모듈의 jniLibs로 싣는다(ADR-0015).
// SWIFT_EXEC는 쓰지 않는다. SwiftPM이 그 이름을 swiftc 경로로 읽어서 manifest 컴파일이 깨진다.
val swiftExecutable: String = System.getenv("SWIFT_CLI")
    ?: "/opt/swift/usr/bin/swift".takeIf { file(it).exists() }
    ?: "${System.getProperty("user.home")}/Library/Developer/Toolchains/swift-6.4.2-RELEASE.xctoolchain/usr/bin/swift"
        .takeIf { file(it).exists() }
    ?: "swift"
val androidNdkHome: String = System.getenv("ANDROID_NDK_HOME")
    ?: System.getenv("ANDROID_HOME")?.let { "$it/ndk/30.0.16248370" }?.takeIf { file(it).exists() }
    ?: "${System.getProperty("user.home")}/Android/Sdk/ndk/30.0.16248370".takeIf { file(it).exists() }
    ?: "${System.getProperty("user.home")}/Library/Android/android-ndk-r30".takeIf { file(it).exists() }
    ?: throw GradleException("Set ANDROID_NDK_HOME to an Android NDK r30 install.")
val swiftAndroidApi: Int = System.getenv("SWIFT_ANDROID_API")?.toInt() ?: 28
val swiftSdkBundle = "swift-6.4.2-RELEASE_android.artifactbundle"
val swiftPackageDir = rootDir.resolve("swift")
val swiftJniLibsDir = layout.buildDirectory.dir("swiftJniLibs")
/** 단독 실행 앱 전용 라이브러리 폴더. `:bridge-demo`가 싣는다. */
val swiftDemoJniLibsDir = layout.buildDirectory.dir("swiftDemoJniLibs")

val swiftToolchainPath: String =
    listOfNotNull(file(swiftExecutable).parentFile?.takeIf { it.isAbsolute }?.path, System.getenv("PATH"))
        .joinToString(File.pathSeparator)
// Windows는 이름이 `Path`다. `PATH`를 따로 넣으면 두 키가 함께 넘어가 swift가 시작할 때 멈춘다(Duplicate values for key).
val pathVariableName: String = System.getenv().keys.firstOrNull { it.equals("PATH", ignoreCase = true) } ?: "PATH"

/** Android ABI → Swift 트리플 아키텍처, NDK 트리플. */
val swiftAbis = mapOf(
    "arm64-v8a" to ("aarch64" to "aarch64-linux-android"),
    "x86_64" to ("x86_64" to "x86_64-linux-android"),
)
// libGrepBridge.so는 동적 라이브러리라 Swift 런타임을 SDK의 .so로 함께 넣는다.
// 필요한 것이 빠져도 빌드는 성공한다. CI가 만든 APK를 Scripts/check-apk-libs.sh로 확인한다.
val swiftRuntimeLibs = listOf(
    "libswiftCore.so", "libswift_Concurrency.so", "libswift_StringProcessing.so", "libswift_RegexParser.so",
    "libswift_Builtin_float.so", "libswift_math.so", "libswiftAndroid.so", "libswiftObservation.so",
    "libswiftSynchronization.so", "libdispatch.so", "libswiftDispatch.so", "libBlocksRuntime.so",
    "libFoundation.so", "libFoundationEssentials.so", "libFoundationInternationalization.so", "lib_FoundationICU.so",
)
val requestedAbis: List<String> =
    (findProperty("swiftAbis") as String?)?.split(",")?.map(String::trim) ?: listOf("arm64-v8a")
// CI의 PR 검사는 -PswiftConfiguration=debug로 최적화를 건너뛰어 교차 빌드 시간을 줄인다. 기본은 release.
val swiftConfiguration: String =
    (findProperty("swiftConfiguration") as String?)?.trim()?.takeIf { it == "debug" || it == "release" } ?: "release"

android {
    namespace = "com.unwrap.grep.core"
    compileSdk = 37

    defaultConfig {
        minSdk = swiftAndroidApi
        ndk { abiFilters += requestedAbis }
    }

    buildFeatures {
        compose = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    sourceSets["main"].jniLibs.directories.add(swiftJniLibsDir.get().asFile.path)
}

fun swiftSdkRoot(): File {
    val home = System.getProperty("user.home")
    return listOf("$home/Library/org.swift.swiftpm/swift-sdks", "$home/.swiftpm/swift-sdks", "$home/.config/swiftpm/swift-sdks")
        .map { file("$it/$swiftSdkBundle") }
        .firstOrNull { it.exists() }
        ?: throw GradleException("Swift SDK for Android not found: $swiftSdkBundle. Run `swift sdk install` first.")
}

fun Exec.swiftEnvironment() {
    workingDir(swiftPackageDir)
    environment("ANDROID_NDK_HOME", androidNdkHome)
    environment(pathVariableName, swiftToolchainPath)
}

/** SwiftPM 동적 제품 [product]를 ABI마다 빌드해 [jniLibsDir]에 넣는 작업들. [withRuntime]이면 Swift 런타임과 libc++도 넣는다. */
fun registerSwiftLibrary(product: String, jniLibsDir: Provider<Directory>, withRuntime: Boolean) = requestedAbis.map { abi ->
    val (swiftArch, ndkTriple) = swiftAbis[abi] ?: throw GradleException("Unsupported ABI: $abi")
    val triple = "$swiftArch-unknown-linux-android$swiftAndroidApi"
    val variantName = abi.replace("-", "").replaceFirstChar(Char::uppercaseChar)
    val buildArgs = listOf("build", "--disable-sandbox", "--swift-sdk", triple, "-c", swiftConfiguration)

    val build = tasks.register<Exec>("swiftBuild$product$variantName") {
        swiftEnvironment()
        commandLine(listOf(swiftExecutable) + buildArgs + listOf("--product", product))
        inputs.file(swiftPackageDir.resolve("Package.swift"))
        inputs.dir(swiftPackageDir.resolve("Sources"))
        inputs.dir(rootDir.resolve("../core/Core"))
        inputs.dir(rootDir.resolve("../core/App"))
        inputs.dir(rootDir.resolve("../core/Features"))
        outputs.upToDateWhen { false } // SwiftPM이 증분 빌드를 맡는다.
        onlyIf { findProperty("skipSwiftBuild") != "true" }
    }

    tasks.register<Copy>("swiftCopy$product$variantName") {
        dependsOn(build)
        if (withRuntime) {
            from(provider { swiftSdkRoot().resolve("swift-android/ndk-sysroot/usr/lib/$ndkTriple") }) {
                include("libc++_shared.so")
            }
            from(provider { swiftSdkRoot().resolve("swift-android/swift-resources/usr/lib/swift-$swiftArch/android") }) {
                include(swiftRuntimeLibs)
                // -Onone(debug) 빌드는 libswiftSwiftOnoneSupport.so에 의존한다. 빠지면 앱이 시작할 때 dlopen에 실패한다.
                if (swiftConfiguration == "debug") include("libswiftSwiftOnoneSupport.so")
            }
        }
        from(provider {
            val output = providers.exec {
                workingDir(swiftPackageDir)
                environment("ANDROID_NDK_HOME", androidNdkHome)
                environment(pathVariableName, swiftToolchainPath)
                commandLine(listOf(swiftExecutable) + buildArgs + "--show-bin-path")
            }.standardOutput.asText.get().trim().lines().last()
            file(output)
        }) {
            include("lib$product.so")
        }
        into(jniLibsDir.map { it.dir(abi) })
    }
}

val swiftLibTasks = registerSwiftLibrary("GrepBridge", swiftJniLibsDir, withRuntime = true)
// 런타임 라이브러리는 데모 앱도 `:bridge`에서 받는다.
val swiftDemoLibTasks = registerSwiftLibrary("GrepBridgeDemo", swiftDemoJniLibsDir, withRuntime = false)

tasks.named("preBuild") { dependsOn(swiftLibTasks) }
tasks.register("swiftDemoLibs") { dependsOn(swiftDemoLibTasks) }

dependencies {
    api(platform(libs.androidx.compose.bom))
    api(libs.androidx.compose.material3)
    api(libs.androidx.activity.compose)
    api(libs.androidx.lifecycle.viewmodel.compose)
    // 로그인 창을 앱 위 Custom Tabs로 연다(iOS ASWebAuthenticationSession과 같은 방식).
    implementation(libs.androidx.browser)

    testImplementation(libs.junit)
    // 셸 테스트가 생성 모델의 JSON을 읽는다. Android의 org.json은 단위 테스트에서 비어 있다.
    testImplementation("org.json:json:20240303")
}
