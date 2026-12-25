#!/usr/bin/env bash
# 구조 규칙 검사(docs/architecture.md "기계 검사" 절, #196).
# git이 추적하는 파일만 본다. 위반이 있으면 목록을 찍고 1로 끝난다.
# 예외는 아래 *_EXCEPTIONS에 "경로  # 이유" 꼴로 둔다. 이유 없는 예외는 두지 않는다.
# 옛 배치에 남은 import는 IMPORT_BASELINE에 파일별로 둔다. 목록은 줄이기만 한다.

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

# import 허용 표(4번 검사)를 아직 어기는 옛 배치 파일. "경로: 모듈 모듈" 꼴이고, 적힌 모듈만 봐준다.
# 치우는 때는 모듈마다 같다(docs/planning/clean-architecture-migration-plan.md).
#   화면의 <기술>Infrastructure                             4단계. 화면이 포트 대신 UseCase를 받는다
#   테스트의 <영역>Data·<기술>Infrastructure·Feature<화면>  4단계. UseCase 대역과 자식 Buildable 대역으로 바꾼다
#   Data의 GrepData·<기술>Infrastructure                    5단계. 공용 …API를 영역 DataSource로 나누고 구현을 Infrastructure로 내린다
#   Foundation                                              5단계. JSON·시간 처리를 Infrastructure로 내린다
# 파일에서 import를 지우면 여기서도 지운다. 남겨 두면 검사가 실패한다.
IMPORT_BASELINE=(
	# Domain
	"core/Core/Domain/Auth/Sources/AccessTokenSubject.swift: Foundation"
	"core/Core/Domain/Search/Sources/PeriodParser.swift: Foundation"
	"core/Core/Domain/Search/Sources/SeekCommand.swift: Foundation"
	"core/Core/Domain/Terminal/Sources/Commands/GatherCommand.swift: Foundation"
	"core/Core/Domain/Terminal/Sources/Commands/RecentCommand.swift: Foundation"
	# Data
	"core/Core/Data/Account/Sources/AccountRepositoryImpl.swift: GrepData NetworkInfrastructure"
	"core/Core/Data/Account/Sources/SettingsAPI.swift: GrepData NetworkInfrastructure"
	"core/Core/Data/Account/Sources/SettingsRepositoryImpl.swift: AuthInfrastructure GrepData NetworkInfrastructure"
	"core/Core/Data/Bundle/Sources/BundleRepositoryImpl.swift: GrepData NetworkInfrastructure"
	"core/Core/Data/Connection/Sources/ConnectionRepositoryImpl.swift: GrepData NetworkInfrastructure"
	"core/Core/Data/Handoff/Sources/HandoffRepositoryImpl.swift: GrepData NetworkInfrastructure"
	"core/Core/Data/Item/Sources/ImportRepositoryImpl.swift: GrepData NetworkInfrastructure"
	"core/Core/Data/Item/Sources/ItemRepositoryImpl.swift: GrepData NetworkInfrastructure"
	"core/Core/Data/Item/Sources/SampleRepositoryImpl.swift: GrepData NetworkInfrastructure"
	"core/Core/Data/Item/Sources/SaveRepositoryImpl.swift: GrepData NetworkInfrastructure"
	"core/Core/Data/Item/Sources/TrashRepositoryImpl.swift: GrepData NetworkInfrastructure"
	"core/Core/Data/Search/Sources/ArchiveAPI.swift: GrepData NetworkInfrastructure"
	"core/Core/Data/Search/Sources/ArchiveQuery.swift: Foundation GrepData"
	"core/Core/Data/Search/Sources/ArchiveRepositoryImpl.swift: AuthInfrastructure GrepData NetworkInfrastructure TimeInfrastructure"
	"core/Core/Data/Search/Sources/SavedSearchRepositoryImpl.swift: GrepData NetworkInfrastructure"
	"core/Core/Data/Search/Sources/SearchRepositoryImpl.swift: GrepData NetworkInfrastructure"
	"core/Core/Data/Sources/BrowseAPI.swift: Foundation NetworkInfrastructure"
	"core/Core/Data/Sources/BundleAPI.swift: Foundation NetworkInfrastructure"
	"core/Core/Data/Sources/ConnectionNoticesAPI.swift: NetworkInfrastructure"
	"core/Core/Data/Sources/ConnectionsAPI.swift: NetworkInfrastructure"
	"core/Core/Data/Sources/EventsAPI.swift: NetworkInfrastructure"
	"core/Core/Data/Sources/HandoffAPI.swift: NetworkInfrastructure"
	"core/Core/Data/Sources/ImportAPI.swift: NetworkInfrastructure"
	"core/Core/Data/Sources/ItemDetailAPI.swift: NetworkInfrastructure"
	"core/Core/Data/Sources/ItemsAPI.swift: Foundation NetworkInfrastructure"
	"core/Core/Data/Sources/MeAPI.swift: Foundation NetworkInfrastructure"
	"core/Core/Data/Sources/ReviseAPI.swift: Foundation NetworkInfrastructure"
	"core/Core/Data/Sources/SamplesAPI.swift: NetworkInfrastructure"
	"core/Core/Data/Sources/SaveBatch.swift: Foundation NetworkInfrastructure"
	"core/Core/Data/Sources/SavedSearchAPI.swift: Foundation NetworkInfrastructure"
	"core/Core/Data/Sources/TrashAPI.swift: Foundation NetworkInfrastructure"
	# 화면
	"core/Features/Common/Sources/ItemRowText.swift: Foundation"
	"core/Features/Common/Sources/ViewJSON.swift: Foundation"
	"core/Features/Desktop/Sources/MoleCopy.swift: Foundation"
	"core/Features/LoggedIn/Interface/LoggedInBuildable.swift: AuthInfrastructure"
	"core/Features/LoggedIn/Sources/RIBs/LoggedInInteractor.swift: AuthInfrastructure"
	"core/Features/LoggedOut/Interface/LoggedOutBuildable.swift: AuthInfrastructure"
	"core/Features/LoggedOut/Sources/RIBs/LoggedOutInteractor.swift: AuthInfrastructure"
	"core/Features/Terminal/Interface/TerminalBuildable.swift: AuthInfrastructure ClipboardInfrastructure FileInfrastructure Foundation HistoryInfrastructure ItemInfrastructure NetworkInfrastructure TimeInfrastructure"
	"core/Features/Terminal/TerminalCommandKit/Sources/TerminalCommandBase.swift: AuthInfrastructure ClipboardInfrastructure FileInfrastructure TimeInfrastructure"
	"core/Features/Terminal/TerminalCommandKit/Sources/TerminalContext.swift: AuthInfrastructure ClipboardInfrastructure FileInfrastructure TimeInfrastructure"
	"core/Features/Terminal/TerminalHandoff/Sources/TerminalHandoffCommands+Handoff.swift: ClipboardInfrastructure"
	"core/Features/Terminal/TerminalMain/Sources/History/TerminalHistory.swift: Foundation"
	"core/Features/Terminal/TerminalMain/Sources/History/TerminalHistoryV1.swift: Foundation"
	"core/Features/Terminal/TerminalMain/Sources/RIBs/Interactor/TerminalInteractor+History.swift: HistoryInfrastructure"
	"core/Features/Terminal/TerminalMain/Sources/RIBs/TerminalBuilder.swift: Foundation"
	"core/Features/Terminal/TerminalMain/Sources/RIBs/TerminalInteractor.swift: AuthInfrastructure ClipboardInfrastructure FileInfrastructure Foundation HistoryInfrastructure ItemInfrastructure NetworkInfrastructure TimeInfrastructure"
	"core/Features/Terminal/TerminalMain/Sources/RIBs/TerminalRouter.swift: Foundation"
	"core/Features/Terminal/TerminalSave/Sources/TerminalSaveCommands.swift: FileInfrastructure Foundation"
	# 화면 테스트
	"core/Features/Archive/ArchiveMain/Tests/ArchiveTests.swift: NetworkInfrastructure SearchData TimeInfrastructure"
	"core/Features/LoggedIn/Tests/LoggedInTabsTests.swift: AccountData AuthInfrastructure BundleData ClipboardInfrastructure ConnectionData FeatureArchive FeatureSettings FeatureTerminal FileInfrastructure HandoffData HistoryInfrastructure ItemData NetworkInfrastructure SearchData TimeInfrastructure"
	"core/Features/LoggedIn/Tests/LoggedInTests.swift: AccountData AuthInfrastructure BundleData ClipboardInfrastructure ConnectionData FeatureTerminal FileInfrastructure HandoffData HistoryInfrastructure ItemData NetworkInfrastructure SearchData TimeInfrastructure"
	"core/Features/LoggedOut/Tests/LoggedOutTests.swift: AuthInfrastructure"
	"core/Features/Settings/SettingsMain/Tests/SettingsTests.swift: AccountData NetworkInfrastructure"
	"core/Features/Terminal/TerminalCommandKit/Testing/FakeTerminalContext.swift: AuthInfrastructure ClipboardInfrastructure FileInfrastructure TimeInfrastructure"
	"core/Features/Terminal/TerminalMain/Tests/TerminalBrowseTests.swift: AuthInfrastructure BundleData ClipboardInfrastructure ConnectionData FileInfrastructure HandoffData HistoryInfrastructure ItemData NetworkInfrastructure SearchData TimeInfrastructure"
	"core/Features/Terminal/TerminalMain/Tests/TerminalFixture.swift: AuthInfrastructure BundleData ClipboardInfrastructure ConnectionData FileInfrastructure HandoffData HistoryInfrastructure ItemData ItemInfrastructure NetworkInfrastructure SearchData TimeInfrastructure"
	"core/Features/Terminal/TerminalMain/Tests/TerminalHandoffTests.swift: NetworkInfrastructure"
	"core/Features/Terminal/TerminalMain/Tests/TerminalHistoryTests.swift: HistoryInfrastructure"
	"core/Features/Terminal/TerminalMain/Tests/TerminalPickTests.swift: NetworkInfrastructure"
	"core/Features/Terminal/TerminalMain/Tests/TerminalSeekTests.swift: AuthInfrastructure BundleData ClipboardInfrastructure ConnectionData FileInfrastructure HandoffData HistoryInfrastructure ItemData NetworkInfrastructure SearchData TimeInfrastructure"
	"core/Features/Terminal/TerminalMain/Tests/TerminalShareFailureTests.swift: ItemInfrastructure"
	"core/Features/Terminal/TerminalMain/Tests/TerminalTests.swift: AuthInfrastructure BundleData ClipboardInfrastructure ConnectionData FileInfrastructure HandoffData HistoryInfrastructure ItemData NetworkInfrastructure SearchData TimeInfrastructure"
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
done < <(git ls-files -z -- 'ios/*.swift' 'mac/*.swift' 'android/swift/Sources/*.swift' 'web/Sources/*.swift')

# 4. import 허용 표(docs/architecture.md 0절, ADR-0029 결정 10)
IMPORT_PREFIX='[[:space:]]*(@[A-Za-z_]+(\([^)]*\))?[[:space:]]+)*((public|package|internal|private|fileprivate)[[:space:]]+)?import[[:space:]]+'
TAB=$'\t'

# import 문을 "경로<탭>모듈" 줄로 뽑는다. FoundationEssentials 같은 Foundation 조각은 Foundation 하나로 센다.
list_imports() {
	git ls-files -z -- "$@" \
		| xargs -0 grep -sHE "^$IMPORT_PREFIX" /dev/null \
		| sed -E "s/^([^:]*):$IMPORT_PREFIX((struct|class|enum|protocol|actor|typealias|func|var|let)[[:space:]]+)?([A-Za-z_][A-Za-z0-9_]*).*/\1$TAB\8/" \
		| sed -E "s/${TAB}Foundation[A-Za-z]*$/${TAB}Foundation/" \
		| sort -u
}

is_business_area() { [ -d "core/Core/Domain/$1" ] || [ -d "core/Core/Data/$1" ]; }

# 아래 검사 함수는 허용하지 않는 import면 problem에 이유를 담는다.
check_domain_import() {
	case "$1" in
		*Domain) ;;
		*) problem="여기서는 <영역>Domain만 가져온다" ;;
	esac
}

# 자기 Domain이 다른 영역 값을 담고 있으면 Data가 그 값을 만들어야 하므로 그 영역 Domain까지 가져올 수 있다(ADR-0034).
# 영역이 없는 공용 GrepData(core/Core/Data/Sources)는 5단계에서 영역 DataSource로 나뉠 때까지 모든 Domain을 쓴다.
check_data_import() {
	local area="$1" module="$2"
	case "$module" in
		"${area}Domain") return ;;
		*Domain)
			[ "$area" = Sources ] && return
			grep -rqsE "^${IMPORT_PREFIX}((struct|class|enum|protocol)[[:space:]]+)?${module}\b" "core/Core/Domain/$area/Sources" && return
			;;
	esac
	problem="Data는 자기 <영역>Domain과 그 Domain이 쓰는 <영역>Domain만 가져온다"
}

check_infrastructure_import() {
	case "$2" in
		"$1Data" | "$1Domain" | "$1Infrastructure") ;;
		*Testing) problem="제품 코드는 테스트 대역을 가져오지 않는다" ;;
		*Data | *Domain) problem="Infrastructure는 자기 영역의 Data·Domain만 가져온다" ;;
		*Infrastructure)
			is_business_area "${2%Infrastructure}" && problem="Infrastructure는 다른 업무 영역의 Infrastructure를 가져오지 않는다" ;;
		Feature* | PresentationCommon | GrepAppRoot) problem="Infrastructure는 화면과 조립을 모른다" ;;
	esac
}

check_screen_import() {
	local screen="$1" module="$2"
	case "$module" in
		*Data | *Infrastructure | *Testing) problem="화면은 데이터 구현과 테스트 대역을 가져오지 않는다" ;;
		RIBs | *Domain | Feature*Interface | PresentationCommon | "$screen"*) ;;
		Feature*) problem="다른 화면은 Interface로만 안다" ;;
		*) problem="화면은 RIBs·<영역>Domain·화면 Interface만 가져온다" ;;
	esac
}

check_interface_import() {
	case "$1" in
		RIBs | *Domain | Feature*Interface | PresentationCommon) ;;
		*) problem="Interface는 RIBs·<영역>Domain·자식 화면 Interface·PresentationCommon만 가져온다" ;;
	esac
}

check_presentation_common_import() {
	case "$1" in
		RIBs | *Domain) ;;
		*) problem="PresentationCommon은 RIBs와 <영역>Domain만 가져온다" ;;
	esac
}

check_screen_test_import() {
	local screen="$1" module="$2"
	case "$module" in
		*Data | *Infrastructure) problem="화면 테스트는 데이터 구현 대신 <영역>Testing을 쓴다" ;;
		"Feature$screen" | Feature*Interface | Feature*Testing) ;;
		Feature*) problem="화면 테스트는 다른 화면의 구현 대신 Testing을 쓴다" ;;
	esac
}

check_core_import() {
	local file="$1" module="$2" name
	problem=""
	case "$file" in
		*/Package.swift) ;;
		core/Features/*)
			name="${file#core/Features/}"
			name="${name%%/*}"
			case "$file" in
				*/Tests/* | */Testing/*) check_screen_test_import "$name" "$module" ;;
				core/Features/Common/*) check_presentation_common_import "$module" ;;
				*/Interface/*) check_interface_import "$module" ;;
				*) check_screen_import "$name" "$module" ;;
			esac
			;;
		core/App/Sources/*)
			case "$module" in
				*Testing) problem="제품 코드는 테스트 대역을 가져오지 않는다" ;;
			esac
			;;
		core/Core/*/Tests/*) ;;
		core/Core/Domain/*) check_domain_import "$module" ;;
		core/Core/Data/*)
			name="${file#core/Core/Data/}"
			check_data_import "${name%%/*}" "$module"
			;;
		core/Core/Infrastructure/*)
			name="${file#core/Core/Infrastructure/}"
			check_infrastructure_import "${name%%/*}" "$module"
			;;
	esac
	[ -n "$problem" ]
}

is_baselined() {
	local file="$1" module="$2" entry
	for entry in ${IMPORT_BASELINE[@]+"${IMPORT_BASELINE[@]}"}; do
		[ "${entry%%:*}" = "$file" ] || continue
		case " ${entry#*:} " in
			*" $module "*) return 0 ;;
		esac
	done
	return 1
}

remaining="$TAB"
while IFS="$TAB" read -r file module; do
	check_core_import "$file" "$module" || continue
	remaining="$remaining$file $module$TAB"
	is_baselined "$file" "$module" || report "$file: $module import($problem)"
done < <(list_imports 'core/*.swift')

# 치운 import를 예외 목록에 남겨 두면 같은 파일에 다시 들어와도 모른다.
for entry in ${IMPORT_BASELINE[@]+"${IMPORT_BASELINE[@]}"}; do
	for module in ${entry#*:}; do
		case "$remaining" in
			*"$TAB${entry%%:*} $module$TAB"*) ;;
			*) report "${entry%%:*}: 이제 $module 위반이 없다. 예외 목록(IMPORT_BASELINE)에서 지운다" ;;
		esac
	done
done

# 5. 플랫폼 제품 코드가 구현체를 조립하거나 테스트 대역을 가져옴(조립은 GrepAppRoot, ADR-0029 결정 9)
# 테스트 대역은 Example 앱과 Android 데모 라이브러리(`…Demo` 타깃)만 쓴다.
while IFS="$TAB" read -r file module; do
	is_test_or_generated "$file" && continue
	case "$module" in
		GrepData) report "$file: $module import(Repository 조립은 GrepAppRoot의 조립 함수를 쓴다)" ;;
		*Data)
			is_business_area "${module%Data}" && report "$file: $module import(Repository 조립은 GrepAppRoot의 조립 함수를 쓴다)" ;;
		*Testing)
			case "$file" in
				ios/Features/*/Example/* | android/swift/Sources/*Demo/*) ;;
				*) report "$file: $module import(제품 코드는 테스트 대역을 가져오지 않는다)" ;;
			esac
			;;
	esac
done < <(list_imports 'ios/*.swift' 'mac/*.swift' 'android/swift/Sources/*.swift' 'web/Sources/*.swift')

# 6. core 파일이 목표 구조(docs/architecture.md 0절) 밖에 있음. 표에 없는 자리는 4번 검사를 지나치므로 자리부터 막는다.
while IFS= read -r -d '' file; do
	case "$file" in
		core/*/Package.swift | core/App/Sources/* | core/App/Tests/*) ;;
		core/Features/*/Shared/*) report "$file: 목표 구조에 없는 자리(업무 규칙은 core/Core, 화면 코드는 화면 모듈에 둔다)" ;;
		core/Features/*/*) ;;
		core/Core/Domain/*/Sources/* | core/Core/Domain/*/Tests/*) ;;
		core/Core/Data/*/Sources/* | core/Core/Data/*/Tests/* | core/Core/Data/Sources/* | core/Core/Data/Tests/*) ;;
		core/Core/Infrastructure/*/Sources/* | core/Core/Infrastructure/*/Tests/*) ;;
		core/Core/Testing/*/Sources/* | core/Core/Testing/*/Tests/*) ;;
		core/Core/Testing/Sources/*) ;;
		*) report "$file: 목표 구조에 없는 자리(core/Core/<계층>/<영역>/Sources·Tests에 둔다)" ;;
	esac
done < <(git ls-files -z -- 'core/*.swift')

if [ "$violations" -gt 0 ]; then
	echo "구조 검사 실패: ${violations}건. 규칙은 docs/architecture.md"
	exit 1
fi
echo "구조 검사 통과"
