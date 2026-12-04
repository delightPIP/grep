// 로그인 모듈의 JS 계약. supabase-js로 구현하고(ADR-BCK-006 결정 2·7: 로그인에만 쓰고 이 모듈 하나에 모은다),
// 코어 `AuthService`(core/Core/Ports/Sources/AuthService.swift)에는 `auth-shell.ts`가 앱 채널 처리로 잇는다(ADR-0024).
// 두더지 링크 확인(`features/desktop-mole/link-lookup.ts`)도 이 계약으로 토큰을 받는다.

import type { AuthProvider, SignInResult } from "../support/view-state";

export type { SignInResult };

export interface AuthService {
  /** 외부 로그인 창을 열고 끝날 때까지 기다린다. */
  signIn(provider: AuthProvider): Promise<SignInResult>;
  /** 이 기기의 세션을 끝낸다. */
  signOut(): Promise<void>;
  /** 계정의 모든 기기 세션을 끝낸다(ACC-002 규칙 4). */
  signOutEverywhere?(): Promise<void>;
  /** 유효한 접근 토큰. 만료됐으면 조용히 갱신한다(ACC-001 규칙 6). 세션이 없거나 갱신에 실패하면 null. */
  accessToken(): Promise<string | null>;
}
