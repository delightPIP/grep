plugins {
    alias(libs.plugins.android.library)
}

// 단독 실행 앱(`:feature:<f>:demo`)의 브리지. 테스트 대역이 든 Swift 라이브러리(libGrepBridgeDemo.so)를 싣고 시작 함수만 더한다.
// 전체 앱은 이 모듈에 의존하지 않는다. .so는 `:bridge`가 빌드한다.
android {
    namespace = "com.unwrap.grep.core.demo"
    compileSdk = 37
    defaultConfig { minSdk = 28 }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    sourceSets["main"].jniLibs.directories.add(
        project(":bridge").layout.buildDirectory.dir("swiftDemoJniLibs").get().asFile.path,
    )
}

tasks.named("preBuild") { dependsOn(":bridge:swiftDemoLibs") }

dependencies {
    api(project(":bridge"))
}
