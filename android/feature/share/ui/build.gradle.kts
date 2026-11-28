plugins {
    alias(libs.plugins.android.library)
    alias(libs.plugins.kotlin.compose)
}

// 공유 받기 결과 시트 순수 뷰(#227, 시안 M4, ADR-0015). `:bridge`에 의존하지 않는다.
android {
    namespace = "com.unwrap.grep.feature.share.ui"
    compileSdk = 37
    defaultConfig { minSdk = 28 }
    buildFeatures { compose = true }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}

dependencies {
    api(platform(libs.androidx.compose.bom))
    api(libs.androidx.compose.material3)

    testImplementation(libs.junit)
}
