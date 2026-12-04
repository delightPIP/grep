// carti-RIBs-Swift Samples/TodoModular/Web/support/channel-tree.tsx를 따른다(라이브러리 ADR-0041).
import { createContext, useContext, useSyncExternalStore, type ComponentType, type ReactNode } from "react";
import type { ChannelFeatureName, ChannelScreen, ChannelStore } from "./generated/view-state";

export type FeatureScreen<F extends ChannelFeatureName> = Extract<ChannelScreen, { feature: F }>;
type FeatureState<F extends ChannelFeatureName> = NonNullable<FeatureScreen<F>["state"]>;
type FeatureAction<F extends ChannelFeatureName> = Parameters<FeatureScreen<F>["dispatch"]>[0];

/** 피처 하나의 React 뷰. 스토어가 준 채널 화면 하나를 그린다. */
export type FeatureView<F extends ChannelFeatureName> = ComponentType<{ screen: FeatureScreen<F> }>;
export type FeatureViews = { [F in ChannelFeatureName]: FeatureView<F> };

const ChannelContext = createContext<{ store: ChannelStore; views: Partial<FeatureViews> } | null>(null);

/**
 * 생성 스토어의 화면 트리를 React 트리 하나로 그린다. 맨 위 화면을 올라간 순서대로 그리고,
 * 부모 뷰는 `ChannelScreenView`로 슬롯의 자식 id를 그린다.
 */
export function ChannelTree({ store, views }: { store: ChannelStore; views: Partial<FeatureViews> }) {
  const roots = useSyncExternalStore(store.subscribe, store.roots);
  return (
    <ChannelContext.Provider value={{ store, views }}>
      {roots.map((screenId) => (
        <ChannelScreenView key={screenId} screenId={screenId} />
      ))}
    </ChannelContext.Provider>
  );
}

/** 화면 id 하나를 그 피처의 뷰로 그린다. id가 없거나 화면이 내려갔으면 그리지 않는다. */
export function ChannelScreenView({ screenId }: { screenId: string | undefined }) {
  const { views } = useChannel();
  const screen = useScreen(screenId);
  if (!screen) return null;
  const View = views[screen.feature] as ComponentType<{ screen: ChannelScreen }> | undefined;
  if (!View) {
    console.error(`RIBsChannel: no view registered for ${screen.feature}`);
    return null;
  }
  return <View screen={screen} />;
}

/**
 * 슬롯의 자식 화면을 피처 타입으로 읽는다. 부모 뷰가 자식 상태를 제 화면 안에 함께 그릴 때 쓴다
 * (로그인 뒤 화면은 터미널·보관함·설정을 탭 하나로 그린다). 자식이 없거나 다른 피처면 undefined다.
 */
export function useChildScreen<F extends ChannelFeatureName>(
  screenId: string | undefined,
  feature: F,
): FeatureScreen<F> | undefined {
  const screen = useScreen(screenId);
  return screen?.feature === feature ? (screen as FeatureScreen<F>) : undefined;
}

/**
 * 어댑터를 피처 뷰로 만든다. 첫 `render` 전(상태가 null)에는 그리지 않는다.
 * `draw`는 생성 타입을 순수 뷰의 props로 바꾸기만 한다. 자식 슬롯은 `screen.slots`로 읽는다.
 */
export function featureView<F extends ChannelFeatureName>(
  draw: (state: FeatureState<F>, dispatch: (action: FeatureAction<F>) => void, screen: FeatureScreen<F>) => ReactNode,
): FeatureView<F> {
  return function ChannelFeatureView({ screen }) {
    const state = screen.state as FeatureState<F> | null;
    if (state === null) return null;
    return <>{draw(state, screen.dispatch as (action: FeatureAction<F>) => void, screen)}</>;
  };
}

function useChannel() {
  const channel = useContext(ChannelContext);
  if (!channel) throw new Error("RIBsChannel: channel views must be inside ChannelTree");
  return channel;
}

function useScreen(screenId: string | undefined): ChannelScreen | undefined {
  const { store } = useChannel();
  return useSyncExternalStore(store.subscribe, () => (screenId === undefined ? undefined : store.screen(screenId)));
}
