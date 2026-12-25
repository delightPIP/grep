#!/bin/bash
# APK 안 네이티브 라이브러리(.so) 검사(ADR-0015)
#
#   1. APK에 공유 코어가 하나만 들어 있다. 전체 앱은 libGrepBridge.so, 테스트 대역을 쓰는 단독 실행 앱은 libGrepBridgeDemo.so다.
#      데모 라이브러리가 GrepBridge를 통째로 품으므로, 둘이 함께 들어가면 제품에 대역이 섞였거나 공유 코어가 두 벌이다.
#   2. APK의 모든 .so가 의존하는 라이브러리(ELF NEEDED)가 같은 ABI 폴더에 있거나 Android 시스템 라이브러리다.
#      하나라도 없으면 앱이 라이브러리를 읽다가 꺼진다.
#
# Swift 런타임 목록(android/bridge/build.gradle.kts의 swiftRuntimeLibs)은 손으로 관리하고, Gradle은 빠진 이름을 알리지 않는다.
# 시스템 라이브러리 이름은 여기에 적지 않고 NDK sysroot의 최소 API 폴더에서 읽는다.
#
# 종료 코드: 0 통과, 1 위반, 2 검사 불가(APK나 NDK가 없음, 읽지 못하는 .so)
# 사용법: ANDROID_NDK_HOME=<NDK 경로> Scripts/check-apk-libs.sh <APK> [APK ...]

set -uo pipefail

BRIDGE="libGrepBridge.so"
DEMO_BRIDGE="libGrepBridgeDemo.so"
# android/bridge/build.gradle.kts의 swiftAndroidApi와 같은 환경 변수, 같은 기본값이다.
API="${SWIFT_ANDROID_API:-28}"

cannot_check() {
    echo "오류: $1" >&2
    exit 2
}

[ $# -gt 0 ] || cannot_check "검사할 APK를 넘기지 않음"
TOOLCHAIN="$(ls -d "${ANDROID_NDK_HOME:-}"/toolchains/llvm/prebuilt/*/ 2>/dev/null | head -n 1)"
READELF="${TOOLCHAIN}bin/llvm-readelf"
[ -n "$TOOLCHAIN" ] && [ -x "$READELF" ] || cannot_check "ANDROID_NDK_HOME에서 llvm-readelf를 찾을 수 없음: '${ANDROID_NDK_HOME:-}'"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

ndk_triple() {
    case "$1" in
        arm64-v8a) echo "aarch64-linux-android" ;;
        armeabi-v7a) echo "arm-linux-androideabi" ;;
        x86) echo "i686-linux-android" ;;
        x86_64) echo "x86_64-linux-android" ;;
        *) return 1 ;;
    esac
}

violations=0
report() {
    echo "위반: $1"
    violations=$((violations + 1))
}

check_abi() {
    local apk="$1" dir="$2" abi triple system lib dynamic needed
    abi="$(basename "$dir")"
    triple="$(ndk_triple "$abi")" || cannot_check "모르는 ABI 폴더: $apk lib/$abi"
    system="${TOOLCHAIN}sysroot/usr/lib/$triple/$API"
    [ -f "$system/libc.so" ] || cannot_check "NDK에 API $API 시스템 라이브러리 폴더가 없음: $system"

    for lib in "$dir"/*.so; do
        dynamic="$("$READELF" -d "$lib")" || cannot_check "읽지 못하는 라이브러리: $apk lib/$abi/$(basename "$lib")"
        while read -r needed; do
            if [ -n "$needed" ] && [ ! -e "$dir/$needed" ] && [ ! -e "$system/$needed" ]; then
                report "$apk lib/$abi: $(basename "$lib")에 필요한 ${needed}가 없음"
            fi
        done <<< "$(sed -n 's/.*(NEEDED).*\[\(.*\)\].*/\1/p' <<< "$dynamic")"
    done
}

for apk in "$@"; do
    [ -f "$apk" ] || cannot_check "APK가 없음: $apk"
    rm -rf "$WORK/apk"
    unzip -q "$apk" 'lib/*/*.so' -d "$WORK/apk"
    status=$?
    # 11은 맞는 파일이 하나도 없다는 뜻이다. 아래에서 공유 코어가 없는 위반으로 알린다.
    [ "$status" -eq 0 ] || [ "$status" -eq 11 ] || cannot_check "APK를 열 수 없음: $apk"

    # AndroidX가 네 ABI를 모두 담고 있어, 빌드하지 않은 ABI 폴더에는 공유 코어가 없다. 한 폴더에라도 있으면 된다.
    has_bridge=false
    has_demo_bridge=false
    ls "$WORK"/apk/lib/*/"$BRIDGE" >/dev/null 2>&1 && has_bridge=true
    ls "$WORK"/apk/lib/*/"$DEMO_BRIDGE" >/dev/null 2>&1 && has_demo_bridge=true
    case "$has_bridge$has_demo_bridge" in
        falsefalse) report "$apk: ${BRIDGE}(단독 실행 앱은 ${DEMO_BRIDGE})가 없음" ;;
        truetrue) report "$apk: ${BRIDGE}와 ${DEMO_BRIDGE}가 함께 들어 있음" ;;
        falsetrue)
            # 전체 앱(:app)은 사용자가 받는 제품이라 데모 라이브러리로 대신할 수 없다.
            case "$apk" in
                android/app/* | */android/app/*) report "$apk: 전체 앱에 ${BRIDGE}가 없음(${DEMO_BRIDGE}만 있음)" ;;
            esac
            ;;
    esac
    for dir in "$WORK"/apk/lib/*/; do
        [ -d "$dir" ] && check_abi "$apk" "${dir%/}"
    done
done

if [ "$violations" -gt 0 ]; then
    echo "APK 라이브러리 검사 위반 ${violations}건. Swift 런타임이면 android/bridge/build.gradle.kts의 swiftRuntimeLibs에 더한다."
    exit 1
fi
echo "APK 라이브러리 검사 통과 (APK $#개)"
