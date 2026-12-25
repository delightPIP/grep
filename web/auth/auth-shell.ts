// 코어 `AuthService`를 앱 채널로 처리한다(ADR-0024). 로그인 모듈(`AuthService`)의 값은 그대로 넘기고,
// 모듈이 예외를 던지면 `unreachable`로 답한다. 코어는 로그인에서는 `연결 끊김`으로, 토큰에서는 세션 없음으로 본다.
import type { AuthServiceShell } from "../support/generated/view-state";
import type { AuthService } from "./auth-service";

const unreachable = { kind: "failure", error: { kind: "unreachable" } } as const;

export function authServiceShell(service: AuthService): AuthServiceShell {
  return {
    async signIn(provider) {
      try {
        return { kind: "success", value: await service.signIn(provider) };
      } catch {
        return unreachable;
      }
    },
    async signOut() {
      try {
        await service.signOut();
        return { kind: "success" };
      } catch {
        return unreachable;
      }
    },
    async clearExpiredSession() {
      try {
        // 웹에는 로그아웃할 때 함께 지울 공유 대기열이 없어 이 기기 로그아웃과 같다.
        await service.signOut();
        return { kind: "success" };
      } catch {
        return unreachable;
      }
    },
    async signOutEverywhere() {
      try {
        // 모든 기기 로그아웃을 모르는 모듈은 이 기기만 끝낸다(코어 `AuthService` 기본 구현과 같다).
        await (service.signOutEverywhere ?? service.signOut).call(service);
        return { kind: "success" };
      } catch {
        return unreachable;
      }
    },
    async accessToken() {
      try {
        return { kind: "success", value: await service.accessToken() };
      } catch {
        return unreachable;
      }
    },
  };
}
