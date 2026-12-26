plugins {
    alias(libs.plugins.android.library)
}

// 공유로 저장 대기열(#220, ADR-AND-001). 다른 앱의 공유로 받은 링크·글·파일을 WorkManager로 올린다.
// 저장 요청은 Swift `ShareSaveHandle`(core `SaveRemoteDataSourceImpl`)이 만든다. Kotlin은 HTTP 요청을 만들지 않는다.
android {
    namespace = "com.unwrap.grep.feature.share.adapter"
    compileSdk = 37
    defaultConfig { minSdk = 28 }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}

dependencies {
    api(project(":bridge"))
    api(project(":feature:share:ui"))
    api(libs.androidx.work.runtime.ktx)

    testImplementation(libs.junit)
    testImplementation("org.json:json:20240303")
}
