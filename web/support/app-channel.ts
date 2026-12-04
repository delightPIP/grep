// carti-RIBs-Swift Samples/TodoModular/Web/support/app-channel.ts를 따른다(라이브러리 ADR-0037).
import { createElement } from "react";
import { createRoot } from "react-dom/client";
import { ChannelTree, type FeatureViews } from "./channel-tree";
import { type ChannelShell, createChannelStore } from "./generated/view-state";
import { init } from "./swift";

export type SwiftExports = Awaited<ReturnType<typeof init>>["exports"];

/**
 * Wasm을 불러오고 앱 채널을 잇는다. `start`에 Swift 진입점을 넘긴다.
 * 스토어와 React 트리(`#app`)는 Swift보다 먼저 만들고, 액션은 Wasm을 불러온 뒤 `receiveChannelMessage`로 보낸다.
 * `shell`은 코어가 채널로 부르는 플랫폼 포트의 브라우저 처리다(라이브러리 결정 0043, ADR-0024).
 * Swift 쪽 짝은 `Sources/GrepWeb/AppChannel.swift`. 불러온 Wasm 내보내기를 돌려준다(두더지 판단이 쓴다).
 */
export async function startWithChannel(
  views: Partial<FeatureViews>,
  start: (exports: SwiftExports, host: { send(message: string): void }) => void,
  shell: ChannelShell,
): Promise<SwiftExports> {
  let receive: (message: string) => void = () => {
    throw new Error("RIBsChannel: Swift is not loaded yet");
  };
  const store = createChannelStore((message) => receive(message), console.error, shell);
  const container = document.getElementById("app");
  if (!container) throw new Error("RIBsChannel: #app not found");
  createRoot(container).render(createElement(ChannelTree, { store, views }));
  const { exports } = await init();
  receive = (message) => exports.receiveChannelMessage(message);
  start(exports, { send: (message) => store.send(message) });
  return exports;
}
