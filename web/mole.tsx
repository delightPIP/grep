// 데스크톱 상주 두더지 창의 진입점(#140). Wasm 코어는 싣지 않는다. 두더지 그림만 그린다.
import { createRoot } from "react-dom/client";
import { tauriDesktopBridge } from "./features/desktop-mole/desktop-bridge";
import { broadcastRelayChannel, requestSave } from "./features/desktop-mole/drop-relay";
import { MoleScreen } from "./features/desktop-mole/mole-screen";

const root = document.getElementById("mole");
const desktop = tauriDesktopBridge();
// 데스크톱 앱 안에서만 놓은 것을 빠른 창 코어로 넘겨 저장한다(ADR-0019).
const channel = desktop ? broadcastRelayChannel() : null;
if (root) {
  createRoot(root).render(<MoleScreen desktop={desktop} relay={channel ? (item) => requestSave(channel, item) : null} />);
}
