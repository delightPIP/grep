// 이미 저장한 링크 찾기(COM-003 규칙 5, openapi `lookupLink`). 두더지 페이지는 빠른 창과 같은 출처라
// 같은 로그인 세션의 토큰으로 서버를 직접 부른다. 확인을 못 하면 `unknown`이고 두더지는 그래도 묻는다.
import type { AuthService } from "../../auth/auth-service";

export type LinkLookupResult = "saved" | "notSaved" | "unknown";
export type LinkLookup = (link: string) => Promise<LinkLookupResult>;

/** [baseUrl]이 비어 있으면 같은 출처로 부른다(ADR-0016). 휴지통 자료는 서버가 404로 준다. */
export function createLinkLookup(
  auth: Pick<AuthService, "accessToken">,
  baseUrl: string,
  fetcher: typeof fetch = fetch,
): LinkLookup {
  return async (link) => {
    const token = await auth.accessToken();
    if (!token) return "unknown";
    try {
      const response = await fetcher(`${baseUrl}/items/lookup?link=${encodeURIComponent(link)}`, {
        headers: { Authorization: `Bearer ${token}` },
      });
      if (response.status === 200) return "saved";
      if (response.status === 404) return "notSaved";
      return "unknown";
    } catch {
      return "unknown";
    }
  };
}
