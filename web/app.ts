// 앱 진입점. 피처별 어댑터와 로그인 모듈, 브라우저 포트, 서버 주소를 넘긴다. 조립은 Swift `GrepAppRoot`가 한다.
import { LoggedInAdapter } from "./features/logged-in/adapter";
import { LoggedOutAdapter } from "./features/logged-out/adapter";
import { broadcastRelayChannel } from "./features/desktop-mole/drop-relay";
import { broadcastControlChannel, listenQuickEscape } from "./features/desktop-mole/quick-control";
import { broadcastMoleChannel, MoleBrainHost } from "./features/desktop-mole/mole-brain";
import { createBrowserAuthService } from "./auth/supabase-auth";
import { browserClipboard } from "./support/browser-clipboard";
import { BrowserFilePort } from "./support/browser-file-port";
import { localHistoryStore } from "./support/local-history-store";
import { init } from "./support/swift";
import { applyStoredTheme } from "./support/theme-store";

// Wasm을 받기 전에 적용해 로그인 화면이 다른 테마로 잠깐 보이지 않게 한다(COM-012 규칙 4).
applyStoredTheme();

// 데스크톱 빠른 창에서 아무도 처리하지 않은 Esc는 창 닫기로 두더지 창에 알린다(DSK-003 규칙 3). 브라우저에서는 받는 쪽이 없다.
const desktopControl = broadcastControlChannel();
listenQuickEscape(desktopControl);

const { exports } = await init();
// 두더지 창이 보낸 소식을 core가 판단해 돌려준다(ADR-0020). 브라우저에서는 보낼 두더지 창이 없다.
const moleBrain = new MoleBrainHost(broadcastMoleChannel(), (event) => exports.moleHandle(event));
const files = new BrowserFilePort();
exports.startGrepApp(
  new LoggedOutAdapter(),
  // 데스크톱 두더지 창이 놓은 것을 넘기는 통로(ADR-0019). 브라우저에서는 보낼 쪽이 없어 쓰이지 않는다.
  new LoggedInAdapter(files, broadcastRelayChannel(), (status) => moleBrain.statusChanged(status)),
  createBrowserAuthService(),
  browserClipboard,
  files,
  localHistoryStore,
  // 비어 있으면 같은 출처로 부른다(서버가 웹을 함께 내보낼 때, ADR-0016).
  import.meta.env.VITE_API_BASE_URL ?? "",
);
