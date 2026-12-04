import { afterEach, describe, expect, it, vi } from "vitest";
import { fetchHTTPTransport } from "./fetch-transport";

afterEach(() => vi.unstubAllGlobals());

const REQUEST = { method: "GET" as const, path: "/me", headers: { authorization: "Bearer t" }, body: null };

describe("fetch HTTP 처리", () => {
  it("서버가답할때_보내면_서버주소를붙여부르고상태와본문바이트를돌려주는지", async () => {
    // given
    const fetchMock = vi.fn(async () => new Response("ok", { status: 404 }));
    vi.stubGlobal("fetch", fetchMock);

    // when
    const result = await fetchHTTPTransport("https://api.example.com").send(REQUEST);

    // then
    expect(result).toEqual({ kind: "success", value: { status: 404, body: [111, 107] } });
    expect(fetchMock).toHaveBeenCalledWith(
      "https://api.example.com/me",
      expect.objectContaining({ method: "GET", headers: { authorization: "Bearer t" }, body: undefined }),
    );
  });

  it("서버에닿지못할때_보내면_unreachable로답하는지", async () => {
    // given
    vi.stubGlobal("fetch", vi.fn(async () => {
      throw new TypeError("Failed to fetch");
    }));

    // when
    const result = await fetchHTTPTransport("").send(REQUEST);

    // then
    expect(result).toEqual({ kind: "failure", error: { kind: "unreachable" } });
  });

  it("시간제한을넘겼을때_보내면_timedOut으로답하는지", async () => {
    // given
    vi.stubGlobal("fetch", vi.fn(async () => {
      throw new DOMException("timeout", "TimeoutError");
    }));

    // when
    const result = await fetchHTTPTransport("").send(REQUEST);

    // then
    expect(result).toEqual({ kind: "failure", error: { kind: "timedOut" } });
  });
});
