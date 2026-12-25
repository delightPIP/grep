import { describe, expect, it, vi } from "vitest";
import type { AuthService } from "./auth-service";
import { authServiceShell } from "./auth-shell";

function service(overrides: Partial<AuthService> = {}): AuthService {
  return {
    signIn: vi.fn(async () => ({ kind: "success" as const })),
    signOut: vi.fn(async () => {}),
    accessToken: vi.fn(async () => "token"),
    ...overrides,
  };
}

describe("로그인 모듈 채널 처리", () => {
  it("로그인이끝났을때_로그인을부르면_모듈의결과를그대로돌려주는지", async () => {
    // given
    const shell = authServiceShell(service({ signIn: async () => ({ kind: "failed", reason: "denied" }) }));

    // when
    const result = await shell.signIn("github");

    // then
    expect(result).toEqual({ kind: "success", value: { kind: "failed", reason: "denied" } });
  });

  it("모듈이예외를던질때_토큰을부르면_unreachable로답하는지", async () => {
    // given
    const shell = authServiceShell(service({ accessToken: async () => Promise.reject(new Error("boom")) }));

    // when
    const result = await shell.accessToken();

    // then
    expect(result).toEqual({ kind: "failure", error: { kind: "unreachable" } });
  });

  it("세션이없을때_토큰을부르면_null을돌려주는지", async () => {
    // given
    const shell = authServiceShell(service({ accessToken: async () => null }));

    // when
    const result = await shell.accessToken();

    // then
    expect(result).toEqual({ kind: "success", value: null });
  });

  it("세션이만료됐을때_만료된세션정리를부르면_이기기세션만끝내는지", async () => {
    // given
    const signOut = vi.fn(async () => {});
    const signOutEverywhere = vi.fn(async () => {});
    const shell = authServiceShell(service({ signOut, signOutEverywhere }));

    // when
    const result = await shell.clearExpiredSession();

    // then
    expect(result).toEqual({ kind: "success" });
    expect(signOut).toHaveBeenCalledOnce();
    expect(signOutEverywhere).not.toHaveBeenCalled();
  });

  it("모듈이예외를던질때_만료된세션정리를부르면_unreachable로답하는지", async () => {
    // given
    const shell = authServiceShell(service({ signOut: async () => Promise.reject(new Error("boom")) }));

    // when
    const result = await shell.clearExpiredSession();

    // then
    expect(result).toEqual({ kind: "failure", error: { kind: "unreachable" } });
  });

  it("모든기기로그아웃이없는모듈일때_모든기기로그아웃을부르면_이기기로그아웃을하는지", async () => {
    // given
    const signOut = vi.fn(async () => {});
    const shell = authServiceShell(service({ signOut }));

    // when
    const result = await shell.signOutEverywhere();

    // then
    expect(result).toEqual({ kind: "success" });
    expect(signOut).toHaveBeenCalledOnce();
  });
});
