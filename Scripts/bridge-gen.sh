#!/usr/bin/env bash
# 앱 채널 코덱과 TS·Kotlin 타입·스토어를 core 화면 계약에서 만든다(carti-RIBs-Swift bridge-gen, 라이브러리 ADR-0037·0041).
# 웹(Swift 코덱 + TS)과 Android(Swift 코덱 + Kotlin)를 한 번씩 만든다.
# 사용법:
#   bash Scripts/bridge-gen.sh           # 생성물을 다시 쓴다
#   bash Scripts/bridge-gen.sh --check   # 생성물이 지금 계약과 같은지만 본다(CI)
# 화면 계약 규칙: core/Features/<피처>/Interface/<피처>Interface.swift에 `<피처>ViewState`·`<피처>ViewAction`,
# 자식 자리가 있으면 `<피처>Slot`을 둔다. 상태 값 타입은 아래 --core-dir 안에 둔다.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT/web"

# bridge-gen은 web 패키지가 의존하는 carti-RIBs-Swift의 명령 플러그인이다. 버전은 web/Package.resolved를 따른다.
# 플러그인이 실패해도 `swift package`가 0으로 끝나는 경우가 있어, 출력의 오류 줄로도 실패를 판정한다.
LOG="$(mktemp)"
trap 'rm -f "$LOG"' EXIT
# 코덱은 --core-dir 안의 모든 파일에서 import를 모은다. Data를 가져오는 원격 구현이 있는 영역은 포트 폴더(Sources/Port)만 적는다.
CONTRACTS=(
  --features-dir ../core/Features
  --core-dir ../core/Core/Domain/Common/Sources
  --core-dir ../core/Core/Domain/Auth/Sources
  --core-dir ../core/Core/Domain/Item/Sources
  --core-dir ../core/Core/Domain/Bundle/Sources
  --core-dir ../core/Core/Domain/Connection/Sources
  --core-dir ../core/Core/Domain/Handoff/Sources
  --core-dir ../core/Core/Infrastructure/Auth/Sources
  --core-dir ../core/Core/Infrastructure/Clipboard/Sources
  --core-dir ../core/Core/Infrastructure/File/Sources
  --core-dir ../core/Core/Infrastructure/Network/Sources/Port
  --core-dir ../core/Core/Infrastructure/History/Sources
  --core-dir ../core/Core/Infrastructure/Item/Sources/Port
  --core-dir ../core/Core/Domain/Terminal/Sources
  --core-dir ../core/Features/Terminal/Interface
  --core-dir ../core/Core/Domain/Search/Sources
  --core-dir ../core/Features/Archive/Interface
  --core-dir ../core/Core/Domain/Account/Sources
  --core-dir ../core/Features/Settings/Interface
  # 포트 모듈. 화면 Interface는 포트를 모르므로(ADR-0029) 코덱이 가져올 모듈을 직접 적는다.
  --extra-import AuthInfrastructure
  --extra-import ClipboardInfrastructure
  --extra-import FileInfrastructure
  --extra-import HistoryInfrastructure
  --extra-import ItemInfrastructure
  --extra-import NetworkInfrastructure
)
generate() {
  swift package --allow-writing-to-package-directory --allow-writing-to-directory ../android bridge-gen     "${CONTRACTS[@]}" "$@" 2>&1 | tee -a "$LOG"
}
generate   --swift-out Sources/GrepWeb/Generated/BridgeCodec.swift   --ts-out support/generated/view-state.ts   "$@"
generate   --swift-out ../android/swift/Sources/GrepBridge/Generated/BridgeCodec.swift   --kotlin-out ../android/bridge/src/main/kotlin/com/unwrap/grep/generated/BridgeModels.kt   --kotlin-package com.unwrap.grep.generated   "$@"
if grep -qE '^error:|bridge-gen error|out-of-date generated file|missing generated file' "$LOG"; then
  exit 1
fi
