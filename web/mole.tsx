// 데스크톱 상주 두더지 창의 진입점(#140). Wasm 코어는 싣지 않는다. 두더지 그림만 그린다.
import { createRoot } from "react-dom/client";
import { tauriDesktopBridge } from "./features/desktop-mole/desktop-bridge";
import { broadcastRelayChannel, requestSave } from "./features/desktop-mole/drop-relay";
import { broadcastControlChannel, type ControlMessage } from "./features/desktop-mole/quick-control";
import { MoleScreen } from "./features/desktop-mole/mole-screen";

const root = document.getElementById("mole");
const desktop = tauriDesktopBridge();
// 데스크톱 앱 안에서만 놓은 것을 빠른 창 코어로 넘겨 저장한다(ADR-0019).
const channel = desktop ? broadcastRelayChannel() : null;
// 빠른 창이 아무도 처리하지 않은 Esc를 알리면 앱에 전해 빠른 창을 닫는다(DSK-003 규칙 3).
const control = desktop ? broadcastControlChannel() : null;
control?.listen((message) => {
  if ((message as ControlMessage)?.type === "hide-quick") desktop?.hideQuick();
});
if (root) {
  createRoot(root).render(<MoleScreen desktop={desktop} control={control} relay={channel ? (item) => requestSave(channel, item) : null} />);
}
