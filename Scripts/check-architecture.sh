#!/usr/bin/env bash
# 구조 규칙 검사(docs/architecture.md "기계 검사" 절, #196).
# git이 추적하는 파일만 본다. 위반이 있으면 목록을 찍고 1로 끝난다.
# 예외는 아래 *_EXCEPTIONS에 "경로  # 이유" 꼴로 둔다. 이유 없는 예외는 두지 않는다.

set -euo pipefail

ROOT_DIR="${1:-$(git rev-parse --show-toplevel)}"
cd "$ROOT_DIR"

MAX_LINES=800

# 800줄을 넘어도 되는 소스 파일.
LONG_FILE_EXCEPTIONS=(
)

# HTTPRequest를 직접 만들어도 되는 플랫폼 파일(core HTTPTransport 포트 구현).
HTTP_REQUEST_EXCEPTIONS=(
)

violations=0

report() {
	echo "✗ $1"
	violations=$((violations + 1))
}

is_excepted() {
	local path="$1"
	shift
	local entry
	for entry in "$@"; do
		[ "${entry%%  #*}" = "$path" ] && return 0
	done
	return 1
}

is_test_or_generated() {
	case "$1" in
		*/Tests/* | */Testing/* | */test/* | */tests/* | *Test.kt | *Tests.swift | *.test.ts | *.test.tsx | */generated/* | */Generated/* | */.build/* | */build/*) return 0 ;;
	esac
	return 1
}

# 1. 소스 파일 800줄 초과(테스트·생성 파일 제외)
while IFS= read -r -d '' file; do
	is_test_or_generated "$file" && continue
	lines=$(wc -l < "$file")
	if [ "$lines" -gt "$MAX_LINES" ] && ! is_excepted "$file" ${LONG_FILE_EXCEPTIONS[@]+"${LONG_FILE_EXCEPTIONS[@]}"}; then
		report "$file: ${lines}줄(${MAX_LINES}줄 초과)"
	fi
done < <(git ls-files -z -- '*.swift' '*.kt' '*.ts' '*.tsx')

# 2. 한 파일에 Builder·Interactor·Router 중 둘 이상
while IFS= read -r -d '' file; do
	roles=$(grep -oE '^[[:space:]]*(@[A-Za-z]+ )*((public|internal|package|private|fileprivate|final|open|nonisolated) )*(class|struct|actor|enum) [A-Za-z0-9_]*(Builder|Interactor|Router)\b' "$file" \
		| grep -oE '(Builder|Interactor|Router)$' | sort -u | wc -l || true)
	if [ "$roles" -gt 1 ]; then
		report "$file: RIB 역할 ${roles}개(Builder·Interactor·Router는 파일 하나에 하나)"
	fi
done < <(git ls-files -z -- 'core/*.swift' | grep -zv '/Tests/' || true)

# 3. 플랫폼이 HTTPRequest를 직접 만듦(core 클라이언트를 쓴다)
while IFS= read -r -d '' file; do
	is_test_or_generated "$file" && continue
	is_excepted "$file" ${HTTP_REQUEST_EXCEPTIONS[@]+"${HTTP_REQUEST_EXCEPTIONS[@]}"} && continue
	if grep -q 'HTTPRequest(' "$file"; then
		report "$file: HTTPRequest 직접 생성(core 클라이언트를 쓴다)"
	fi
done < <(git ls-files -z -- 'ios/*.swift' 'android/swift/Sources/*.swift' 'web/Sources/*.swift')

# 4. 피처 Domain·Interface 타깃이 GrepData를 가져옴
while IFS= read -r -d '' file; do
	if grep -qE '^[[:space:]]*(@[A-Za-z]+ )*((public|internal|package) )?import GrepData\b' "$file"; then
		report "$file: Domain·Interface 타깃의 GrepData import(계약은 데이터 구현을 모른다)"
	fi
done < <(git ls-files -z -- 'core/Features/*.swift' | grep -zE '/(Shared/Domain|Interface)/' | grep -zv '/Tests/' || true)

if [ "$violations" -gt 0 ]; then
	echo "구조 검사 실패: ${violations}건. 규칙은 docs/architecture.md"
	exit 1
fi
echo "구조 검사 통과"
