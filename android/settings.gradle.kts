rootProject.name = "grep-android"

// AGP·AndroidX는 Google 저장소에서만 찾는다(CI에서 AGP 플러그인을 못 찾는 일이 반복돼 순서를 앞으로 옮김).
pluginManagement {
    repositories {
        google {
            content {
                includeGroupByRegex("com\\.android.*")
                includeGroupByRegex("com\\.google.*")
                includeGroupByRegex("androidx.*")
            }
        }
        gradlePluginPortal()
        mavenCentral()
    }
}

dependencyResolutionManagement {
    repositories {
        google {
            content {
                includeGroupByRegex("com\\.android.*")
                includeGroupByRegex("com\\.google.*")
                includeGroupByRegex("androidx.*")
            }
        }
        mavenCentral()
    }
}

// µFeature 구조(ADR-0015). 공유 코어는 ../core, Android 화면 객체와 JNI는 swift/에 있다.
//   :bridge                Swift .so 빌드, 앱 채널(생성 스토어·모델), 플랫폼 포트 셸, 공용 Compose 도우미
//   :bridge-demo           단독 실행 앱 전용 .so(테스트 대역 포함)와 시작 함수. :app은 의존하지 않는다
//   :feature:<f>:ui        순수 Compose 화면. :bridge에 의존하지 않는다
//   :feature:<f>:adapter   채널 화면 상태를 :ui 값으로 바꾸고 액션을 보내는 화면
//   :feature:<f>:demo      피처 하나만 띄우는 앱
//   :app                   모든 :adapter를 잇는 전체 앱
include(":bridge", ":bridge-demo", ":app")
listOf("loggedout", "terminal", "loggedin").forEach { feature ->
    include(":feature:$feature:ui", ":feature:$feature:adapter", ":feature:$feature:demo")
}
// 공유로 저장(ADR-AND-001). 대기열(#220)과 받는 결과 시트(#227). 받는 액티비티는 :app에 둔다.
include(":feature:share:ui", ":feature:share:adapter")
