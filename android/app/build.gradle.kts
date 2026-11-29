import java.util.Properties

plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.compose)
}

// 서버 주소와 Supabase 공개 값(iOS `Secrets.xcconfig`와 같은 자리). 커밋하지 않는 local.properties의 `grep.*`,
// 없으면 같은 이름의 Gradle 속성(`-Pgrep.supabaseUrl=…`)에서 읽는다. 비어 있으면 앱은 로그인 창을 열지 않는다.
val localProperties = Properties().apply {
    rootProject.file("local.properties").takeIf { it.isFile }?.inputStream()?.use { load(it) }
}

fun grepConfig(name: String): String {
    val value = localProperties.getProperty("grep.$name") ?: providers.gradleProperty("grep.$name").orNull
    return value.orEmpty().trim().replace("\\", "").replace("\"", "")
}

// 모든 피처 어댑터 모듈을 잇는 앱. Swift 쪽은 GrepAppController(GrepAppRoot)가 맡는다.
android {
    namespace = "com.unwrap.grep"
    compileSdk = 37

    defaultConfig {
        applicationId = "com.unwrap.grep"
        minSdk = 28
        targetSdk = 37
        versionCode = 1
        versionName = "0.1"
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
        buildConfigField("String", "GREP_API_BASE_URL", "\"${grepConfig("apiBaseUrl")}\"")
        buildConfigField("String", "GREP_SUPABASE_URL", "\"${grepConfig("supabaseUrl")}\"")
        buildConfigField("String", "GREP_SUPABASE_PUBLISHABLE_KEY", "\"${grepConfig("supabasePublishableKey")}\"")
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}

dependencies {
    implementation(project(":feature:loggedout:adapter"))
    implementation(project(":feature:terminal:adapter"))
    implementation(project(":feature:loggedin:adapter"))
    implementation(project(":feature:share:adapter"))

    testImplementation(libs.junit)
    androidTestImplementation(platform(libs.androidx.compose.bom))
    androidTestImplementation(libs.androidx.compose.ui.test.junit4)
    androidTestImplementation(libs.androidx.test.junit)
    androidTestImplementation(libs.androidx.test.runner)
    androidTestImplementation(libs.androidx.test.espresso)
    debugImplementation(libs.androidx.compose.ui.test.manifest)
}
