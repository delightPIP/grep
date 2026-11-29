import { describe, expect, it, vi } from "vitest";
import { createLinkLookup } from "./link-lookup";

function response(status: number, body: unknown = {}) {
  return new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
}

describe("이미 저장한 링크 찾기(COM-003 규칙 5)", () => {
  it("저장한링크일때_찾으면_토큰을실어lookup을부르고saved를주는지", async () => {
    // given
    const fetcher = vi.fn().mockResolvedValue(response(200, { number: 7 }));
    const lookup = createLinkLookup({ accessToken: async () => "tok" }, "https://api.test", fetcher);

    // when
    const result = await lookup("https://example.com/a?b=1&c=2");

    // then
    expect(result).toBe("saved");
    const [url, init] = fetcher.mock.calls[0];
    expect(url).toBe("https://api.test/items/lookup?link=https%3A%2F%2Fexample.com%2Fa%3Fb%3D1%26c%3D2");
    expect(new Headers(init.headers).get("Authorization")).toBe("Bearer tok");
  });

  it("저장하지않은링크이거나휴지통에있을때_찾으면_404라notSaved를주는지", async () => {
    // given
    const lookup = createLinkLookup({ accessToken: async () => "tok" }, "", vi.fn().mockResolvedValue(response(404)));

    // when / then
    expect(await lookup("https://example.com/a")).toBe("notSaved");
  });

  it("로그인전이면_부르지않고unknown을주는지", async () => {
    // given
    const fetcher = vi.fn();
    const lookup = createLinkLookup({ accessToken: async () => null }, "", fetcher);

    // when / then
    expect(await lookup("https://example.com/a")).toBe("unknown");
    expect(fetcher).not.toHaveBeenCalled();
  });

  it("서버오류이거나연결이안될때_찾으면_unknown을주는지", async () => {
    // given
    const failing = createLinkLookup({ accessToken: async () => "tok" }, "", vi.fn().mockResolvedValue(response(500)));
    const offline = createLinkLookup({ accessToken: async () => "tok" }, "", vi.fn().mockRejectedValue(new TypeError("offline")));

    // when / then
    expect(await failing("https://example.com/a")).toBe("unknown");
    expect(await offline("https://example.com/a")).toBe("unknown");
  });
});
