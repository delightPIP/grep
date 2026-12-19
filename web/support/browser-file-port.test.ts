import { afterEach, describe, expect, it, vi } from "vitest";
import { BrowserFilePort } from "./browser-file-port";

const UPLOAD_URL = "https://storage.example.com/object/upload/sign/items/a.pdf?token=t";

function pdf(name = "결제.pdf"): File {
  return new File(["%PDF-1.7"], name, { type: "application/pdf" });
}

function stubFetch(result: () => Promise<Response>) {
  const fetchMock = vi.fn(result);
  vi.stubGlobal("fetch", fetchMock);
  return fetchMock;
}

afterEach(() => vi.unstubAllGlobals());

describe("브라우저 파일 포트", () => {
  it("2GiB이상파일을끌어다놓았을때_쥐면_코어가받을수있는가장큰크기로넘기는지", () => {
    // given: 코어는 크기를 32비트 정수로 읽는다. 넘는 값을 주면 놓기 전체가 버려진다
    const port = new BrowserFilePort();
    const huge = pdf("영상.mov");
    Object.defineProperty(huge, "size", { value: 3 * 1024 * 1024 * 1024 });

    // when
    const held = port.hold([huge]);

    // then
    expect(held).toEqual([{ id: "file-1", name: "영상.mov", size: 2 ** 31 - 1 }]);
  });

  it("파일두개를끌어다놓았을때_쥐면_서로다른이름표와이름과크기를돌려주는지", () => {
    // given
    const port = new BrowserFilePort();
    const files = [pdf("a.pdf"), pdf("b.pdf")];

    // when
    const held = port.hold(files);

    // then
    expect(held.map((file) => file.name)).toEqual(["a.pdf", "b.pdf"]);
    expect(held.map((file) => file.size)).toEqual([files[0].size, files[1].size]);
    expect(held[0].id).not.toBe(held[1].id);
  });

  it("쥔파일이있을때_올리면_서명URL로파일을PUT하는지", async () => {
    // given
    const fetchMock = stubFetch(async () => new Response(null, { status: 200 }));
    const port = new BrowserFilePort();
    const file = pdf();
    const [held] = port.hold([file]);

    // when
    const result = await port.upload(held.id, UPLOAD_URL);

    // then
    expect(result).toEqual({ kind: "success" });
    expect(fetchMock).toHaveBeenCalledWith(UPLOAD_URL, expect.objectContaining({ method: "PUT", body: file }));
  });

  it("저장소가2xx밖으로답할때_올리면_rejected로끝나는지", async () => {
    // given
    stubFetch(async () => new Response(null, { status: 403 }));
    const port = new BrowserFilePort();
    const [held] = port.hold([pdf()]);

    // when
    const result = await port.upload(held.id, UPLOAD_URL);

    // then
    expect(result).toEqual({ kind: "failure", error: { kind: "rejected" } });
  });

  it("서버에닿지못할때_올리면_unreachable로끝나는지", async () => {
    // given
    stubFetch(async () => {
      throw new TypeError("Failed to fetch");
    });
    const port = new BrowserFilePort();
    const [held] = port.hold([pdf()]);

    // when
    const result = await port.upload(held.id, UPLOAD_URL);

    // then
    expect(result).toEqual({ kind: "failure", error: { kind: "unreachable" } });
  });

  it("시간제한을넘겼을때_올리면_timedOut으로끝나는지", async () => {
    // given
    stubFetch(async () => {
      throw new DOMException("signal timed out", "TimeoutError");
    });
    const port = new BrowserFilePort();
    const [held] = port.hold([pdf()]);

    // when
    const result = await port.upload(held.id, UPLOAD_URL);

    // then
    expect(result).toEqual({ kind: "failure", error: { kind: "timedOut" } });
  });

  it("쥔적없는이름표일때_올리면_요청없이missingFile로끝나는지", async () => {
    // given
    const fetchMock = stubFetch(async () => new Response(null, { status: 200 }));
    const port = new BrowserFilePort();

    // when
    const result = await port.upload("없는-이름표", UPLOAD_URL);

    // then
    expect(result).toEqual({ kind: "failure", error: { kind: "missingFile" } });
    expect(fetchMock).not.toHaveBeenCalled();
  });

  it("파일을놓은뒤일때_올리면_missingFile로끝나는지", async () => {
    // given
    stubFetch(async () => new Response(null, { status: 200 }));
    const port = new BrowserFilePort();
    const [held] = port.hold([pdf()]);
    await port.release(held.id);

    // when
    const result = await port.upload(held.id, UPLOAD_URL);

    // then
    expect(result).toEqual({ kind: "failure", error: { kind: "missingFile" } });
  });

  it("쥔HTML파일이있을때_글로읽으면_파일내용을돌려주는지", async () => {
    // given
    const port = new BrowserFilePort();
    const [held] = port.hold([new File(["<DL></DL>"], "bookmarks.html", { type: "text/html" })]);

    // when
    const result = await port.readText(held.id);

    // then
    expect(result).toEqual({ kind: "success", value: "<DL></DL>" });
  });

  it("놓은파일일때_글로읽으면_파일없음으로답하는지", async () => {
    // given
    const port = new BrowserFilePort();
    const [held] = port.hold([pdf()]);
    await port.release(held.id);

    // when
    const result = await port.readText(held.id);

    // then
    expect(result).toEqual({ kind: "failure", error: { kind: "missingFile" } });
  });
});
