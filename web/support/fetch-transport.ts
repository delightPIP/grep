// 코어 `HTTPTransport`의 브라우저 처리. 코어가 앱 채널로 부른다(ADR-0024). 지운 Swift `FetchHTTPTransport`와 같게 동작한다.
// carti-RIBs-Swift Samples/TodoModular/Web/support/fetch-transport.ts를 따른다.
import type { HTTPRequest, HTTPTransportShell } from "./generated/view-state";

/** 이 시간 안에 응답이 없으면 `응답 없음`으로 본다(COM-010, 08 6절 14번). 코어는 시간 제한을 두지 않는다. */
export const TIMEOUT_MILLIS = 10_000;
const TIMEOUT_ERROR_NAME = "TimeoutError";

/**
 * 서버 주소(`baseURL`)를 요청 경로 앞에 붙여 `fetch`로 보낸다(ADR-0011 결정 3). 비어 있으면 같은 출처로 부른다(ADR-0016).
 * 상태 코드가 오류여도 응답을 돌려준다. 응답을 받지 못하면 `unreachable`, 시간 제한을 넘기면 `timedOut`이다.
 * `baseURL`이 다른 출처면 브라우저가 CORS를 적용한다. 거부되면 `fetch`가 네트워크 오류와 같은 `TypeError`로 거절해
 * `unreachable`로 끝난다. 원인은 브라우저 콘솔에만 남는다.
 * Swift가 호출을 취소해도 요청은 끝까지 간다. 늦은 응답은 Swift 채널이 버린다.
 */
export function fetchHTTPTransport(baseURL: string): HTTPTransportShell {
  return {
    async send(request: HTTPRequest) {
      let response: Response;
      let bytes: ArrayBuffer;
      try {
        response = await fetch(baseURL + request.path, {
          method: request.method,
          headers: request.headers,
          body: request.body ?? undefined,
          signal: AbortSignal.timeout(TIMEOUT_MILLIS),
        });
        bytes = await response.arrayBuffer();
      } catch (error) {
        const timedOut = error instanceof DOMException && error.name === TIMEOUT_ERROR_NAME;
        return { kind: "failure", error: { kind: timedOut ? "timedOut" : "unreachable" } };
      }
      return { kind: "success", value: { status: response.status, body: Array.from(new Uint8Array(bytes)) } };
    },
  };
}
