plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.compose)
}

// 피처 하나만 띄우는 앱(ADR-0015). Swift 쪽은 FeatureDemoController가 맡는다.
android {
    namespace = "com.unwrap.grep.feature.loggedout.demo"
    compileSdk = 37
    defaultConfig {
        applicationId = "com.unwrap.grep.feature.loggedout.demo"
        minSdk = 28
        targetSdk = 37
        versionCode = 1
        versionName = "0.1"
    }
    buildFeatures { compose = true }
    // `:bridge-demo`의 libGrepBridgeDemo.so가 같은 코드를 품는다. 둘을 함께 싣지 않는다.
    packaging { jniLibs.excludes += "**/libGrepBridge.so" }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}

dependencies {
    implementation(project(":feature:loggedout:adapter"))
    implementation(project(":bridge-demo"))
}
