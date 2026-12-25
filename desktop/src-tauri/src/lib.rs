//! 그렙 데스크톱 첫 실험(#140). 웹 화면은 빠른 창이 배포 주소를 그대로 띄우고,
//! 브라우저로 못 하는 것(상주 두더지·전역 단축키·트레이·클립보드 알림·전체 화면 감지·켤 때 시작)만 여기서 한다.
//! shortcut: 실험용 뼈대다. 저장 연동과 정책 값은 실험 결과로 ADR·DSK 정책을 확정한 뒤 붙인다.

mod card;
mod clipboard;
mod fullscreen;
mod hiding;
mod placement;
mod settings;

use hiding::Hiding;
use settings::Settings;
use std::sync::atomic::Ordering;
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};
use tauri::menu::{CheckMenuItem, Menu, MenuItem};
use tauri::tray::TrayIconBuilder;
use tauri::webview::NewWindowResponse;
use tauri::{AppHandle, Emitter, Listener, Manager, WebviewUrl, WebviewWindowBuilder, WindowEvent};
use tauri_plugin_autostart::{MacosLauncher, ManagerExt};
use tauri_plugin_global_shortcut::{GlobalShortcutExt, ShortcutState};

const MOLE: &str = "mole";
const QUICK: &str = "quick";
/// 배포 주소(ADR-0016: 웹·API가 같은 주소).
const WEB_URL: &str = "https://grep-l7kv.onrender.com/";
/// DSK-003 기본 단축키.
const QUICK_SHORTCUT: &str = "CommandOrControl+Shift+G";
/// DSK-001 `1시간 숨기기`.
const HIDE_FOR: Duration = Duration::from_secs(60 * 60);
/// `1시간 숨기기` 안내 카드를 보이는 시간. 두더지 카드(DSK-002 로그 카드)와 같은 3초.
const HIDING_CARD_FOR: Duration = Duration::from_secs(3);
/// 빠른 창과 두더지 창 사이 틈(물리 픽셀).
const QUICK_GAP: i32 = 8;

pub fn run() {
    tauri::Builder::default()
        // 맨 먼저 등록한다. 두 번째 실행은 setup 전에 첫 앱에 알리고 끝나, 두더지·트레이·단축키를 또 만들지 않는다(DSK-001 규칙 13, #350).
        .plugin(tauri_plugin_single_instance::init(|app, _argv, _cwd| reopen(app)))
        .plugin(tauri_plugin_global_shortcut::Builder::new().build())
        .plugin(tauri_plugin_autostart::init(MacosLauncher::LaunchAgent, None))
        .plugin(tauri_plugin_clipboard_manager::init())
        .setup(|app| {
            app.manage(Hiding::default());
            let handle = app.handle().clone();
            let settings = Arc::new(Settings::load(&handle));
            let first_autostart = enable_autostart_once(&handle, &settings);
            let shortcut_error = register_quick_shortcut(&handle);
            tell_mole_when_ready(&handle, startup_notices(first_autostart, shortcut_error));
            let web = web_url();
            build_quick(&handle, &web)?;
            let mole = build_mole(&handle, &web)?;
            placement::restore_and_track(&handle, &mole);
            let _ = mole.show();
            listen_open_quick(&handle);
            card::watch(&handle, MOLE);
            build_tray(&handle, settings.clone())?;
            clipboard::watch(handle.clone(), settings);
            fullscreen::watch(handle.clone(), MOLE);
            Ok(())
        })
        .on_window_event(|window, event| {
            if let WindowEvent::CloseRequested { api, .. } = event {
                match on_close_requested(window.label()) {
                    OnClose::Hide => {
                        api.prevent_close();
                        let _ = window.hide();
                    }
                    OnClose::Keep => api.prevent_close(),
                    OnClose::Close => {}
                }
            }
        })
        .run(tauri::generate_context!())
        .expect("그렙 데스크톱을 시작하지 못함");
}

/// 웹 주소. 개발 빌드에서만 `GREP_WEB_URL=http://localhost:5173/`로 로컬 웹을 띄울 수 있다.
/// 배포 빌드는 환경 변수를 읽지 않는다. 읽으면 환경 변수 하나로 두더지 창에 다른 사이트를 띄울 수 있다.
/// 두더지 창 권한(capabilities/default.json `remote`)에 없는 주소면 창을 끌어 옮길 수 없다.
fn web_url() -> tauri::Url {
    #[cfg(debug_assertions)]
    if let Some(url) = std::env::var("GREP_WEB_URL").ok().and_then(|raw| raw.parse().ok()) {
        return url;
    }
    WEB_URL.parse().expect("WEB_URL은 올바른 주소")
}

/// 상주 두더지 창(DSK-001). 두더지와 옆 카드 자리를 합친 크기로 고정하고, 빈 곳은 클릭이 지나가게 한다(card.rs). 웹의 `/mole.html`을 띄워 두더지 그림·동작을 웹과 한 벌로 쓰고,
/// 빠른 창과 같은 출처라 로그인 세션도 같이 쓴다. 놓기는 웹 페이지가 브라우저 표준으로 받는다.
fn build_mole(app: &AppHandle, web: &tauri::Url) -> tauri::Result<tauri::WebviewWindow> {
    let url = web.join("mole.html").expect("mole.html 주소");
    WebviewWindowBuilder::new(app, MOLE, WebviewUrl::External(url))
        .title("grep")
        .inner_size(card::WINDOW_SIZE.0, card::WINDOW_SIZE.1)
        .resizable(false)
        .decorations(false)
        .transparent(true)
        .always_on_top(true)
        .skip_taskbar(true)
        .shadow(false)
        .visible(false)
        .disable_drag_drop_handler()
        .build()
}

/// 빠른 창(DSK-003, 420×548). 배포된 웹을 `?quick=1`로 띄워 상태줄에 `Esc 닫기`를 보인다(U8-B2-06).
/// 웹 로그인은 팝업(`window.open`)으로 하므로 그 팝업은 허용한다. 기본값은 막혀 있어 웹이 `권한 거부`로 끝난다.
fn build_quick(app: &AppHandle, web: &tauri::Url) -> tauri::Result<()> {
    let mut url = web.clone();
    url.set_query(Some("quick=1"));
    WebviewWindowBuilder::new(app, QUICK, WebviewUrl::External(url))
        .title("grep")
        .inner_size(420.0, 548.0)
        .visible(false)
        // 웹 터미널이 끌어 놓기를 직접 받게 한다. 켜 두면 Tauri가 파일을 먼저 가져가 웹에 놓기 이벤트가 오지 않는다.
        .disable_drag_drop_handler()
        .on_new_window(|url, _features| match new_window_target(&url) {
            NewWindow::InApp => NewWindowResponse::Allow,
            NewWindow::Browser => {
                open_in_browser(&url);
                NewWindowResponse::Deny
            }
            NewWindow::Blocked => NewWindowResponse::Deny,
        })
        .build()?;
    Ok(())
}

/// 빠른 창이 열려는 새 창을 어디서 열지.
#[derive(Debug, PartialEq)]
enum NewWindow {
    /// 앱 안의 팝업 창.
    InApp,
    /// 기본 브라우저.
    Browser,
    /// 열지 않는다.
    Blocked,
}

/// 웹 로그인 팝업(`about:blank`으로 연 뒤 로그인 주소로 옮긴다, DSK-003 규칙 8)만 앱 안에서 연다.
/// 그 밖의 웹 주소(저장한 자료의 원본 열기 등)는 기본 브라우저로 넘긴다. 앱 안 팝업에는 주소 표시줄이 없어 어느 사이트인지 알 수 없다.
fn new_window_target(url: &tauri::Url) -> NewWindow {
    match url.scheme() {
        "about" if url.as_str() == "about:blank" => NewWindow::InApp,
        "http" | "https" => NewWindow::Browser,
        _ => NewWindow::Blocked,
    }
}

/// 기본 브라우저로 연다. [new_window_target]이 http(s)로 가려낸 주소만 넘긴다.
#[cfg(windows)]
fn open_in_browser(url: &tauri::Url) {
    use windows_sys::Win32::UI::Shell::ShellExecuteW;
    use windows_sys::Win32::UI::WindowsAndMessaging::SW_SHOWNORMAL;
    let wide = |text: &str| text.encode_utf16().chain(std::iter::once(0)).collect::<Vec<u16>>();
    let (verb, target) = (wide("open"), wide(url.as_str()));
    // SAFETY: 두 문자열은 0으로 끝나고 이 호출 동안 살아 있다. 나머지 인자는 null을 받는다.
    unsafe {
        ShellExecuteW(std::ptr::null_mut(), verb.as_ptr(), target.as_ptr(), std::ptr::null(), std::ptr::null(), SW_SHOWNORMAL);
    }
}

#[cfg(not(windows))]
fn open_in_browser(_url: &tauri::Url) {}

/// 등록에 실패하면(다른 앱이 쓰는 중 등) 이유를 돌려준다. 두더지에게는 화면이 뜬 뒤에 알린다(DSK-003 규칙 4).
fn register_quick_shortcut(app: &AppHandle) -> Option<String> {
    let result = app.global_shortcut().on_shortcut(QUICK_SHORTCUT, |app, _shortcut, event| {
        if event.state() == ShortcutState::Pressed {
            toggle_quick(app);
        }
    });
    result.err().map(|error| {
        let error = error.to_string();
        eprintln!("빠른 창 단축키를 등록하지 못함: {error}");
        shortcut_failure_reason(&error).to_string()
    })
}

/// 카드에 보일 실패 이유(DSK-003 사용자 문구). 라이브러리의 영어 문장은 카드 폭에서 잘려 그대로 보이지 않는다.
// shortcut: 플러그인(tauri-plugin-global-shortcut 2.4.1)이 오류를 문장으로만 넘겨 앞머리로 가려낸다.
// 문장이 바뀌면 `등록하지 못함`으로 보인다. 플러그인이 오류 종류를 넘기면 그것으로 바꾼다.
fn shortcut_failure_reason(error: &str) -> &'static str {
    if error.starts_with("HotKey already registered") {
        "다른 앱이 쓰는 중"
    } else {
        "등록하지 못함"
    }
}

/// 두더지 페이지가 보내는 소식으로 빠른 창을 다룬다.
/// `open-quick`(로그인 버튼, DSK-002 규칙 11), `toggle-quick`(두더지 누르기, DSK-003 규칙 1), `hide-quick`(Esc, 규칙 3).
fn listen_open_quick(app: &AppHandle) {
    let handle = app.clone();
    app.listen_any("open-quick", move |_event| show_quick(&handle));
    let handle = app.clone();
    app.listen_any("toggle-quick", move |_event| toggle_quick(&handle));
    let handle = app.clone();
    app.listen_any("hide-quick", move |_event| {
        if let Some(quick) = handle.get_webview_window(QUICK) {
            let _ = quick.hide();
        }
    });
}

fn show_quick(app: &AppHandle) {
    let Some(quick) = app.get_webview_window(QUICK) else { return };
    // 최소화돼 있으면 보이기만으로는 뜨지 않고, 창 크기도 작게 나와 자리를 잘못 셈한다.
    let _ = quick.unminimize();
    place_quick(app, &quick);
    let _ = quick.show();
    let _ = quick.set_focus();
}

/// 이미 켜져 있는데 다시 실행됐을 때(DSK-001 규칙 13). 숨긴 두더지를 다시 보이고 빠른 창을 연다.
/// 아이콘을 연달아 눌러도 빠른 창이 닫히지 않게 토글이 아니라 열기만 한다.
fn reopen(app: &AppHandle) {
    unhide_mole(app);
    show_quick(app);
}

/// `1시간 숨기기`를 풀고(돌던 타이머도 무효) 두더지를 보인다. 전체 화면 앱이 앞에 있으면 숨은 채로 두고,
/// 전체 화면이 끝날 때 감시(fullscreen.rs)가 띄운다(규칙 3 우선). 안내 카드가 떠 있는 중이면 카드도 거둔다.
fn unhide_mole(app: &AppHandle) {
    if let Some(hiding) = app.try_state::<Hiding>() {
        hiding.release();
    }
    end_hiding_card(app);
    if hiding::should_show(false, fullscreen::in_front()) {
        set_mole_visible(app, true);
    }
}

fn toggle_quick(app: &AppHandle) {
    let Some(quick) = app.get_webview_window(QUICK) else { return };
    let (visible, minimized) = (quick.is_visible().unwrap_or(false), quick.is_minimized().unwrap_or(false));
    if should_hide_quick(visible, minimized) {
        let _ = quick.hide();
    } else {
        show_quick(app);
    }
}

/// 보이는 창만 숨긴다. 최소화한 창도 `보임`으로 나와, 따로 보지 않으면 단축키가 창을 여는 대신 숨긴다.
fn should_hide_quick(visible: bool, minimized: bool) -> bool {
    visible && !minimized
}

/// 창을 닫으라는 요청을 어떻게 할지.
#[derive(Debug, PartialEq)]
enum OnClose {
    /// 닫지 않고 숨긴다.
    Hide,
    /// 닫지 않고 그대로 둔다.
    Keep,
    /// 닫는다.
    Close,
}

/// 빠른 창은 닫아도 끝내지 않고 숨긴다. 두더지는 상주하므로(DSK-001 규칙 1·2) 닫지 않는다. 닫히면 되살릴 길이 없다.
/// 그 밖의 창(로그인 팝업)은 닫는다.
fn on_close_requested(label: &str) -> OnClose {
    match label {
        QUICK => OnClose::Hide,
        MOLE => OnClose::Keep,
        _ => OnClose::Close,
    }
}

/// 빠른 창을 둘 자리.
#[derive(Debug, PartialEq)]
enum QuickSpot {
    /// 두더지 위(DSK-003 규칙 2).
    AboveMole,
    /// 커서가 있는 모니터의 아래 가운데(규칙 6).
    Default,
}

/// 두더지가 보이면 두더지 위, `1시간 숨기기`나 전체 화면 때문에 숨어 있으면 기본 자리다.
fn quick_spot(mole_visible: bool) -> QuickSpot {
    if mole_visible { QuickSpot::AboveMole } else { QuickSpot::Default }
}

fn place_quick(app: &AppHandle, quick: &tauri::WebviewWindow) {
    let mole_visible = app.get_webview_window(MOLE).is_some_and(|mole| mole.is_visible().unwrap_or(false));
    match quick_spot(mole_visible) {
        QuickSpot::AboveMole => place_quick_above_mole(app, quick),
        QuickSpot::Default => place_quick_at_default(app, quick),
    }
}

/// 빠른 창을 기본 자리, 곧 지금 커서가 있는 모니터의 작업 영역 아래 가운데에 띄운다(DSK-003 규칙 6).
/// 커서가 있는 모니터를 모르면 주 모니터다.
fn place_quick_at_default(app: &AppHandle, quick: &tauri::WebviewWindow) {
    let monitor = app
        .cursor_position()
        .ok()
        .and_then(|cursor| app.monitor_from_point(cursor.x, cursor.y).ok().flatten())
        .or_else(|| app.primary_monitor().ok().flatten());
    let (Some(monitor), Ok(size), Ok(scale)) = (monitor, quick.outer_size(), quick.scale_factor()) else { return };
    // 배율이 다른 모니터로 옮기면 창 크기가 바뀐다. 지금 크기로 셈하면 가운데를 벗어나고 아래로 넘친다.
    let size = placement::rescaled(size, scale, monitor.scale_factor());
    let _ = quick.set_position(placement::bottom_center(*monitor.work_area(), size));
}

/// 빠른 창을 두더지 바로 위, 오른쪽 끝을 맞춰 띄운다(DSK-003 규칙 2). 화면 밖으로 나가면 작업 영역 안으로 넣는다.
fn place_quick_above_mole(app: &AppHandle, quick: &tauri::WebviewWindow) {
    let Some(mole) = app.get_webview_window(MOLE) else { return };
    let (Ok(mole_pos), Some(mole_right), Ok(quick_size)) = (mole.outer_position(), card::mole_right(&mole), quick.outer_size()) else {
        return;
    };
    let mut x = mole_right - quick_size.width as i32;
    let mut y = mole_pos.y - quick_size.height as i32 - QUICK_GAP;
    if let Ok(Some(monitor)) = mole.current_monitor() {
        let area = monitor.work_area();
        let right = area.position.x + area.size.width as i32 - quick_size.width as i32;
        let bottom = area.position.y + area.size.height as i32 - quick_size.height as i32;
        x = x.clamp(area.position.x, right.max(area.position.x));
        y = y.clamp(area.position.y, bottom.max(area.position.y));
    }
    let _ = quick.set_position(tauri::PhysicalPosition::new(x, y));
}

/// 컴퓨터 켤 때 시작은 기본 켬이다(DSK-001 규칙 8). 처음 실행할 때 한 번 켜고, 그 뒤로는 사용자가 트레이에서 바꾼 대로 둔다.
/// 이미 켜져 있으면 지금 실행 파일 경로로 다시 등록한다. 설치판으로 바꿔도 예전 경로가 남지 않게 한다.
/// 이번에 처음 켰으면 true. shortcut: 설치 화면 체크가 아직 없어 늘 첫 실행 카드로 알린다. 설치 프로그램에 체크가 생기면(#274) 그때는 알리지 않는다.
fn enable_autostart_once(app: &AppHandle, settings: &Settings) -> bool {
    if settings.autostart_initialized.load(Ordering::SeqCst) {
        if app.autolaunch().is_enabled().unwrap_or(false) {
            let _ = app.autolaunch().enable();
        }
        return false;
    }
    if let Err(error) = app.autolaunch().enable() {
        eprintln!("컴퓨터 켤 때 시작을 켜지 못함: {error}");
        return false;
    }
    settings.autostart_initialized.store(true, Ordering::SeqCst);
    settings.save(app);
    true
}

/// 앱이 시작하며 두더지에게 알릴 소식(이름, 내용).
/// 첫 실행에서 켤 때 시작을 켰으면(DSK-001 규칙 8), 단축키를 등록하지 못했으면(DSK-003 규칙 4) 알린다.
fn startup_notices(first_autostart: bool, shortcut_error: Option<String>) -> Vec<(&'static str, Option<String>)> {
    let autostart = first_autostart.then_some(("autostart-enabled", None));
    let shortcut = shortcut_error.map(|reason| ("shortcut-failed", Some(reason)));
    autostart.into_iter().chain(shortcut).collect()
}

/// 두더지 화면이 듣기를 건 뒤(`mole-ready`) 미뤄 둔 소식을 보낸다. 창보다 앱 시작이 먼저라 바로 보내면 잃는다.
/// 한 번만 보낸다. 화면을 다시 불러와도 또 알리지 않는다.
fn tell_mole_when_ready(app: &AppHandle, notices: Vec<(&'static str, Option<String>)>) {
    let pending = Mutex::new(notices);
    let handle = app.clone();
    app.listen_any("mole-ready", move |_event| {
        let notices = pending.lock().map(|mut held| std::mem::take(&mut *held)).unwrap_or_default();
        for (name, payload) in notices {
            let _ = handle.emit_to(MOLE, name, payload);
        }
    });
}

/// 트레이: 빠른 창, 1시간 숨기기, 다시 보이기, 컴퓨터 켤 때 시작, 복사한 링크 알림, 종료(DSK-001 규칙 6~8, COM-003 규칙 1).
/// 설정 창이 없어 체크 항목이 설정을 대신한다.
fn build_tray(app: &AppHandle, settings: Arc<Settings>) -> tauri::Result<()> {
    let autostart_on = app.autolaunch().is_enabled().unwrap_or(false);
    let open = MenuItem::with_id(app, "open", "빠른 창 열기", true, None::<&str>)?;
    let hide = MenuItem::with_id(app, "hide", "1시간 숨기기", true, None::<&str>)?;
    let show = MenuItem::with_id(app, "show", "다시 보이기", true, None::<&str>)?;
    let autostart = CheckMenuItem::with_id(app, "autostart", "컴퓨터 켤 때 시작", true, autostart_on, None::<&str>)?;
    let links = CheckMenuItem::with_id(app, "links", "복사한 링크 알림", true, settings.clipboard_links(), None::<&str>)?;
    let quit = MenuItem::with_id(app, "quit", "종료", true, None::<&str>)?;
    let menu = Menu::with_items(app, &[&open, &hide, &show, &autostart, &links, &quit])?;
    let mut tray = TrayIconBuilder::new().menu(&menu).tooltip("grep");
    if let Some(icon) = app.default_window_icon() {
        tray = tray.icon(icon.clone());
    }
    tray.on_menu_event(move |app, event| match event.id.as_ref() {
        "open" => toggle_quick(app),
        "hide" => hide_mole_for(app, HIDE_FOR),
        "show" => unhide_mole(app),
        "autostart" => set_autostart(app, &autostart),
        "links" => {
            settings.clipboard_links.store(links.is_checked().unwrap_or(false), Ordering::SeqCst);
            settings.save(app);
        }
        "quit" => app.exit(0),
        _ => {}
    })
    .build(app)?;
    Ok(())
}

/// 메뉴 체크는 누를 때 이미 뒤집혀 있다. 그 값대로 켜고 끄며, 실패하면 체크를 실제 상태로 되돌린다.
fn set_autostart(app: &AppHandle, item: &CheckMenuItem<tauri::Wry>) {
    let want = item.is_checked().unwrap_or(false);
    let manager = app.autolaunch();
    let result = if want { manager.enable() } else { manager.disable() };
    if let Err(error) = result {
        eprintln!("컴퓨터 켤 때 시작을 바꾸지 못함: {error}");
        let _ = item.set_checked(manager.is_enabled().unwrap_or(false));
    }
}

fn set_mole_visible(app: &AppHandle, visible: bool) {
    if let Some(mole) = app.get_webview_window(MOLE) {
        let _ = if visible { mole.show() } else { mole.hide() };
    }
}

/// 숨김 안내 카드를 거두라고 두더지 화면에 알린다(U9-B-01). 거두지 않으면 두더지가 다시 뜰 때 카드가 남는다.
/// 다른 카드가 떠 있으면 core가 그 카드를 둔다(`MoleEvent.hidingEnded`).
fn end_hiding_card(app: &AppHandle) {
    let _ = app.emit_to(MOLE, "mole-hiding-ended", ());
}

/// 두더지 자리에 안내 카드를 잠깐 보이고 숨긴다(DSK-001 규칙 11). [duration] 뒤 저절로 다시 뜬다(규칙 7).
/// 그 사이 숨김을 풀면(다시 보이기·다시 실행) 숨기지도, 일찍 띄우지도 않는다(hiding.rs).
fn hide_mole_for(app: &AppHandle, duration: Duration) {
    let Some(ticket) = app.try_state::<Hiding>().map(|hiding| hiding.start()) else { return };
    let _ = app.emit_to(MOLE, "mole-hiding", ());
    let app = app.clone();
    std::thread::spawn(move || {
        std::thread::sleep(HIDING_CARD_FOR);
        if app.state::<Hiding>().is_hidden() {
            end_hiding_card(&app);
            set_mole_visible(&app, false);
        }
        hiding::wait_counting_suspend(duration, Instant::now, std::thread::sleep);
        if app.state::<Hiding>().expire(ticket) && hiding::should_show(false, fullscreen::in_front()) {
            set_mole_visible(&app, true);
        }
    });
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn 숨기기시간은_1시간인지() {
        // given / when / then: DSK-001 값 숨기기 1시간
        assert_eq!(HIDE_FOR, Duration::from_secs(60 * 60));
    }

    #[test]
    fn 단축키를등록하지못했을때_시작소식을만들면_이유와함께들어있는지() {
        // given: DSK-003 규칙 4
        let shortcut_error = Some("이미 쓰는 중".to_string());

        // when
        let notices = startup_notices(false, shortcut_error);

        // then
        assert_eq!(notices, vec![("shortcut-failed", Some("이미 쓰는 중".to_string()))]);
    }

    #[test]
    fn 첫실행에서켤때시작을켰을때_시작소식을만들면_그소식이들어있는지() {
        // given / when: DSK-001 규칙 8
        let notices = startup_notices(true, None);

        // then
        assert_eq!(notices, vec![("autostart-enabled", None)]);
    }

    #[test]
    fn 첫실행이고단축키도실패했을때_시작소식을만들면_첫실행이먼저인지() {
        // given: DSK-003 규칙 4. 두더지는 첫 실행 카드를 닫은 뒤에 단축키 카드를 보인다
        let shortcut_error = Some("다른 앱이 쓰는 중".to_string());

        // when
        let notices = startup_notices(true, shortcut_error);

        // then
        assert_eq!(notices.iter().map(|(name, _)| *name).collect::<Vec<_>>(), vec!["autostart-enabled", "shortcut-failed"]);
    }

    #[test]
    fn 한시간숨기기나전체화면으로두더지가숨었을때_빠른창자리를고르면_기본자리인지() {
        // given: DSK-003 규칙 6. (사용자가 숨김, 전체 화면 앱이 앞에 있음)
        let hidden = [(true, false), (false, true), (true, true)];

        // when
        let spots = hidden.map(|(user_hidden, fullscreen)| quick_spot(hiding::should_show(user_hidden, fullscreen)));

        // then
        assert_eq!(spots, [QuickSpot::Default, QuickSpot::Default, QuickSpot::Default]);
    }

    #[test]
    fn 두더지가보일때_빠른창자리를고르면_두더지위인지() {
        // given: DSK-003 규칙 2
        let mole_visible = hiding::should_show(false, false);

        // when
        let spot = quick_spot(mole_visible);

        // then
        assert_eq!(spot, QuickSpot::AboveMole);
    }

    #[test]
    fn 알릴일이없을때_시작소식을만들면_비어있는지() {
        // given / when
        let notices = startup_notices(false, None);

        // then
        assert!(notices.is_empty());
    }

    fn url(raw: &str) -> tauri::Url {
        raw.parse().expect("테스트 주소")
    }

    #[test]
    fn 로그인팝업을열려할때_새창을어디서열지정하면_앱안에서여는지() {
        // given: 웹 로그인은 `window.open("about:blank", "grep-login")`으로 연다(DSK-003 규칙 8)
        let popup = url("about:blank");

        // when / then
        assert_eq!(new_window_target(&popup), NewWindow::InApp);
    }

    #[test]
    fn 저장한자료의원본링크를열려할때_새창을어디서열지정하면_기본브라우저로넘기는지() {
        // given / when / then
        assert_eq!(new_window_target(&url("https://example.com/a?b=1&c=2")), NewWindow::Browser);
        assert_eq!(new_window_target(&url("http://example.com/")), NewWindow::Browser);
    }

    #[test]
    fn 웹주소가아닌것을열려할때_새창을어디서열지정하면_열지않는지() {
        // given / when / then: 파일·스크립트·다른 앱을 여는 주소
        assert_eq!(new_window_target(&url("file:///C:/Windows/System32/calc.exe")), NewWindow::Blocked);
        assert_eq!(new_window_target(&url("javascript:alert(1)")), NewWindow::Blocked);
        assert_eq!(new_window_target(&url("ms-settings:privacy")), NewWindow::Blocked);
        assert_eq!(new_window_target(&url("about:srcdoc")), NewWindow::Blocked);
    }

    #[test]
    fn 빠른창이최소화돼있을때_단축키를누르면_숨기지않고여는지() {
        // given: 최소화한 창도 `보임`으로 나온다
        let (visible, minimized) = (true, true);

        // when / then
        assert!(!should_hide_quick(visible, minimized));
    }

    #[test]
    fn 빠른창이보이거나숨어있을때_단축키를누르면_보이면숨기고숨었으면여는지() {
        // given / when / then
        assert!(should_hide_quick(true, false));
        assert!(!should_hide_quick(false, false));
    }

    #[test]
    fn 창을닫으라는요청이왔을때_어떻게할지정하면_빠른창은숨기고두더지는그대로두고팝업은닫는지() {
        // given / when / then: 두더지는 상주한다(DSK-001 규칙 1·2). 닫히면 되살릴 길이 없다
        assert_eq!(on_close_requested(QUICK), OnClose::Hide);
        assert_eq!(on_close_requested(MOLE), OnClose::Keep);
        assert_eq!(on_close_requested("login-popup"), OnClose::Close);
    }

    #[test]
    fn 다른앱이단축키를쓰고있을때_실패이유를정하면_다른앱이쓰는중인지() {
        // given: 다른 앱이 먼저 잡았을 때 라이브러리가 주는 문장(global-hotkey 0.8.0 `Error::AlreadyRegistered`)
        let error = "HotKey already registered: HotKey { mods: Modifiers(CONTROL | SHIFT), key: KeyG, id: 34078745 }";

        // when / then
        assert_eq!(shortcut_failure_reason(error), "다른 앱이 쓰는 중");
    }

    #[test]
    fn 그밖의이유로단축키를등록하지못했을때_실패이유를정하면_등록하지못함인지() {
        // given / when / then
        assert_eq!(shortcut_failure_reason("Unable to register hotkey: unknown key"), "등록하지 못함");
        assert_eq!(shortcut_failure_reason(""), "등록하지 못함");
    }

    #[test]
    fn 빠른창기본단축키는_Ctrl_Shift_G인지() {
        // given / when / then: DSK-003 기본 단축키(맥은 Cmd)
        assert_eq!(QUICK_SHORTCUT, "CommandOrControl+Shift+G");
    }
}
