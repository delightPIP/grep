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
#   GrepCore                     3단계. 포트를 Core/Infrastructure/<기술>로 옮기고 GrepDomain 재수출을 없앤다
#   GrepData                     5단계. 공용 …API를 영역 DataSource로 나눈다
#   Foundation                   5단계. JSON·시간 처리를 Infrastructure로 내린다
#   테스트의 <영역>Data·Feature<화면>  4단계. UseCase 대역과 자식 Buildable 대역으로 바꾼다
# 파일에서 import를 지우면 여기서도 지운다. 남겨 두면 검사가 실패한다.
IMPORT_BASELINE=(
	# Domain
	"core/Core/Domain/Sources/AccessTokenSubject.swift: Foundation"
	"core/Core/Domain/Sources/Archive/ItemRowText.swift: Foundation"
	"core/Core/Domain/Sources/Search/PeriodParser.swift: Foundation"
	"core/Core/Domain/Sources/Search/SeekCommand.swift: Foundation"
	"core/Core/Domain/Sources/Values/DeviceTime.swift: Foundation"
	"core/Core/Domain/Sources/ViewJSON/ViewJSON.swift: Foundation"
	"core/Core/Domain/Terminal/Sources/Commands/GatherCommand.swift: Foundation"
	"core/Core/Domain/Terminal/Sources/Commands/RecentCommand.swift: Foundation"
	# Data
	"core/Core/Data/Account/Sources/AccountRepositoryImpl.swift: GrepCore GrepData"
	"core/Core/Data/Account/Sources/SettingsAPI.swift: GrepCore GrepData"
	"core/Core/Data/Account/Sources/SettingsRepositoryImpl.swift: GrepCore GrepData"
	"core/Core/Data/Bundle/Sources/BundleRepositoryImpl.swift: GrepCore GrepData"
	"core/Core/Data/Connection/Sources/ConnectionRepositoryImpl.swift: GrepCore GrepData"
	"core/Core/Data/Handoff/Sources/HandoffRepositoryImpl.swift: GrepCore GrepData"
	"core/Core/Data/Item/Sources/ImportRepositoryImpl.swift: GrepCore GrepData"
	"core/Core/Data/Item/Sources/ItemRepositoryImpl.swift: GrepCore GrepData"
	"core/Core/Data/Item/Sources/SampleRepositoryImpl.swift: GrepCore GrepData"
	"core/Core/Data/Item/Sources/SaveRepositoryImpl.swift: GrepCore GrepData"
	"core/Core/Data/Item/Sources/TrashRepositoryImpl.swift: GrepCore GrepData"
	"core/Core/Data/Search/Sources/ArchiveAPI.swift: GrepCore GrepData"
	"core/Core/Data/Search/Sources/ArchiveQuery.swift: Foundation GrepCore GrepData"
	"core/Core/Data/Search/Sources/ArchiveRepositoryImpl.swift: GrepCore GrepData"
	"core/Core/Data/Search/Sources/SavedSearchRepositoryImpl.swift: GrepCore GrepData"
	"core/Core/Data/Search/Sources/SearchRepositoryImpl.swift: GrepCore GrepData"
	"core/Core/Data/Sources/BrowseAPI.swift: Foundation GrepCore"
	"core/Core/Data/Sources/BundleAPI.swift: Foundation GrepCore"
	"core/Core/Data/Sources/ConnectionNoticesAPI.swift: GrepCore"
	"core/Core/Data/Sources/ConnectionsAPI.swift: GrepCore"
	"core/Core/Data/Sources/EventsAPI.swift: GrepCore"
	"core/Core/Data/Sources/FetchOutcome.swift: GrepCore"
	"core/Core/Data/Sources/HandoffAPI.swift: GrepCore"
	"core/Core/Data/Sources/ImportAPI.swift: GrepCore"
	"core/Core/Data/Sources/ItemDetailAPI.swift: GrepCore"
	"core/Core/Data/Sources/ItemsAPI.swift: Foundation GrepCore"
	"core/Core/Data/Sources/MeAPI.swift: Foundation GrepCore"
	"core/Core/Data/Sources/ReviseAPI.swift: Foundation GrepCore"
	"core/Core/Data/Sources/SamplesAPI.swift: GrepCore"
	"core/Core/Data/Sources/SaveBatch.swift: Foundation GrepCore"
	"core/Core/Data/Sources/SavedSearchAPI.swift: Foundation GrepCore"
	"core/Core/Data/Sources/TrashAPI.swift: Foundation GrepCore"
	# 화면
	"core/Features/Archive/ArchiveMain/Sources/ArchiveState+With.swift: GrepCore"
	"core/Features/Archive/ArchiveMain/Sources/RIBs/ArchiveBuilder.swift: GrepCore"
	"core/Features/Archive/ArchiveMain/Sources/RIBs/ArchiveInteractor.swift: GrepCore"
	"core/Features/Archive/Interface/ArchiveBuildable.swift: GrepCore"
	"core/Features/Archive/Interface/ArchiveInterface.swift: GrepCore"
	"core/Features/Archive/Interface/ArchiveState+ViewJSON.swift: GrepCore"
	"core/Features/Archive/Interface/ArchiveState.swift: GrepCore"
	"core/Features/Desktop/Sources/MoleCopy.swift: Foundation"
	"core/Features/LoggedIn/Interface/LoggedInBuildable.swift: GrepCore"
	"core/Features/LoggedIn/Sources/RIBs/LoggedInBuilder.swift: GrepCore"
	"core/Features/LoggedIn/Sources/RIBs/LoggedInInteractor.swift: GrepCore"
	"core/Features/LoggedIn/Sources/RIBs/LoggedInRouter.swift: GrepCore"
	"core/Features/LoggedOut/Interface/LoggedOutBuildable.swift: GrepCore"
	"core/Features/LoggedOut/Interface/LoggedOutInterface.swift: GrepCore"
	"core/Features/LoggedOut/Sources/RIBs/LoggedOutBuilder.swift: GrepCore"
	"core/Features/LoggedOut/Sources/RIBs/LoggedOutInteractor.swift: GrepCore"
	"core/Features/LoggedOut/Sources/RIBs/LoggedOutRouter.swift: GrepCore"
	"core/Features/Settings/Interface/SettingsBuildable.swift: GrepCore"
	"core/Features/Settings/Interface/SettingsInterface.swift: GrepCore"
	"core/Features/Settings/Interface/SettingsState+ViewJSON.swift: GrepCore"
	"core/Features/Settings/Interface/SettingsState.swift: GrepCore"
	"core/Features/Settings/SettingsMain/Sources/RIBs/SettingsBuilder.swift: GrepCore"
	"core/Features/Settings/SettingsMain/Sources/RIBs/SettingsInteractor.swift: GrepCore"
	"core/Features/Terminal/Interface/TerminalBuildable.swift: Foundation GrepCore"
	"core/Features/Terminal/Interface/TerminalInterface.swift: GrepCore"
	"core/Features/Terminal/Interface/View/TerminalViewContract.swift: GrepCore"
	"core/Features/Terminal/TerminalCommandKit/Sources/TerminalCommandBase.swift: GrepCore"
	"core/Features/Terminal/TerminalCommandKit/Sources/TerminalContext.swift: GrepCore"
	"core/Features/Terminal/TerminalBrowse/Sources/TerminalBrowseCommands+Gather.swift: GrepCore"
	"core/Features/Terminal/TerminalBrowse/Sources/TerminalBrowseCommands+Peek.swift: GrepCore"
	"core/Features/Terminal/TerminalBrowse/Sources/TerminalBrowseCommands.swift: GrepCore"
	"core/Features/Terminal/TerminalCollections/Sources/TerminalCollectionCommands+Bundle.swift: GrepCore"
	"core/Features/Terminal/TerminalCollections/Sources/TerminalCollectionCommands+Revise.swift: GrepCore"
	"core/Features/Terminal/TerminalCollections/Sources/TerminalCollectionCommands+Trash.swift: GrepCore"
	"core/Features/Terminal/TerminalCollections/Sources/TerminalCollectionCommands.swift: GrepCore"
	"core/Features/Terminal/TerminalConnections/Sources/TerminalConnectionCommands.swift: GrepCore"
	"core/Features/Terminal/TerminalHandoff/Sources/HandoffResult+Kinds.swift: GrepCore"
	"core/Features/Terminal/TerminalHandoff/Sources/TerminalHandoffCommands+Handoff.swift: GrepCore"
	"core/Features/Terminal/TerminalHandoff/Sources/TerminalHandoffCommands+Pick.swift: GrepCore"
	"core/Features/Terminal/TerminalHandoff/Sources/TerminalHandoffCommands+Pipe.swift: GrepCore"
	"core/Features/Terminal/TerminalHandoff/Sources/TerminalHandoffCommands.swift: GrepCore"
	"core/Features/Terminal/TerminalMain/Sources/History/TerminalHistory.swift: Foundation GrepCore"
	"core/Features/Terminal/TerminalMain/Sources/History/TerminalHistoryV1.swift: Foundation GrepCore"
	"core/Features/Terminal/TerminalMain/Sources/RIBs/Interactor/TerminalInteractor+History.swift: GrepCore"
	"core/Features/Terminal/TerminalMain/Sources/RIBs/TerminalBuilder.swift: Foundation GrepCore"
	"core/Features/Terminal/TerminalMain/Sources/RIBs/TerminalInteractor.swift: Foundation GrepCore"
	"core/Features/Terminal/TerminalMain/Sources/RIBs/TerminalRouter.swift: Foundation GrepCore"
	"core/Features/Terminal/TerminalSave/Sources/KeepCommand.swift: GrepCore"
	"core/Features/Terminal/TerminalSave/Sources/TerminalSaveCommands+Import.swift: GrepCore"
	"core/Features/Terminal/TerminalSave/Sources/TerminalSaveCommands+Samples.swift: GrepCore"
	"core/Features/Terminal/TerminalSave/Sources/TerminalSaveCommands.swift: Foundation GrepCore"
	# 화면 테스트
	"core/Features/Archive/ArchiveMain/Tests/ArchiveTests.swift: SearchData"
	"core/Features/LoggedIn/Tests/LoggedInTabsTests.swift: AccountData BundleData ConnectionData FeatureArchive FeatureSettings FeatureTerminal HandoffData ItemData SearchData"
	"core/Features/LoggedIn/Tests/LoggedInTests.swift: AccountData BundleData ConnectionData FeatureTerminal HandoffData ItemData SearchData"
	"core/Features/Settings/SettingsMain/Tests/SettingsTests.swift: AccountData"
	"core/Features/Terminal/TerminalMain/Tests/TerminalBrowseTests.swift: BundleData ConnectionData HandoffData ItemData SearchData"
	"core/Features/Terminal/TerminalMain/Tests/TerminalFixture.swift: BundleData ConnectionData HandoffData ItemData SearchData"
	"core/Features/Terminal/TerminalMain/Tests/TerminalSeekTests.swift: BundleData ConnectionData HandoffData ItemData SearchData"
	"core/Features/Terminal/TerminalMain/Tests/TerminalTests.swift: BundleData ConnectionData HandoffData ItemData SearchData"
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

check_data_import() {
	case "$2" in
		"$1Domain" | GrepDomain) ;;
		*) problem="Data는 자기 <영역>Domain만 가져온다" ;;
	esac
}

check_infrastructure_import() {
	case "$2" in
		"$1Data" | "$1Domain" | "$1Infrastructure" | GrepDomain) ;;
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
		RIBs | *Domain | Feature*Interface) ;;
		*) problem="Interface는 RIBs·<영역>Domain·자식 화면 Interface만 가져온다" ;;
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
				core/Features/Common/*) check_domain_import "$module" ;;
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
		core/Core/Ports/*) check_infrastructure_import Ports "$module" ;;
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
		core/Core/*) ;;
		*) report "$file: 목표 구조에 없는 자리" ;;
	esac
done < <(git ls-files -z -- 'core/*.swift')

if [ "$violations" -gt 0 ]; then
	echo "구조 검사 실패: ${violations}건. 규칙은 docs/architecture.md"
	exit 1
fi
echo "구조 검사 통과"
