// 화면 계약. 원본은 core 화면 계약(core/Features/*/Interface의 Swift ViewState·ViewAction)이고,
// 타입은 bridge-gen이 만든 `generated/view-state.ts`다(Scripts/bridge-gen.sh). 여기서는 다시 내보내고,
// 뷰가 쓰던 이름과 뷰만 쓰는 묶음 타입을 둔다. 값을 고칠 때는 Swift 계약을 고치고 생성물을 다시 만든다.
// 순수 뷰(features/*/view.tsx)는 이 타입만 안다. 어댑터(features/*/adapter.tsx)가 채널 화면을 이 타입으로 넘긴다.
import type {
  ArchiveState,
  LoggedOutViewState,
  LoggedOutViewStateNotice,
  Mole,
  SettingsState,
  TerminalViewState,
  TerminalViewStateLine,
} from "./generated/view-state";

export type * from "./generated/view-state";

export type TerminalLine = TerminalViewStateLine;
export type LoggedOutNotice = LoggedOutViewStateNotice;
export type LoggedOutState = LoggedOutViewState;
/** #175 땅굴 두더지가 지금 할 동작(디자인 시스템 9절, 시안 08). `seq`가 바뀌면 같은 동작도 다시 한다. */
export type MoleCue = Mole;

/**
 * 로그인 뒤 화면(터미널·보관함·설정 탭). 어댑터가 터미널 화면 상태와 그 자리에 놓인 탭 화면 상태를 모은다.
 * 탭은 처음 열기 전이면 null이다.
 */
export type LoggedInState = TerminalViewState & {
  archive: ArchiveState | null;
  settings: SettingsState | null;
};
