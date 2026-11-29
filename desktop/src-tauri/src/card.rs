//! 두더지 옆 카드 자리(DSK-001 값, 시안 D3 "옆에 로그 카드"). 창은 처음부터 두더지 + 카드 자리 크기로 고정한다.
//! 창 크기를 바꾸면 투명 창의 웹 화면이 새 크기로 다시 그려지기 전 장면이 비쳐 깜빡였다(크기 변경과 웹 그리기가 맞춰지지 않음).
//! 대신 빈 곳은 클릭이 뒤 창으로 지나가게 한다: 마우스가 두더지 위, 또는 카드가 떠 있을 때 카드 위에 있을 때만 창이 마우스를 받는다.
//! 카드는 보통 두더지 왼쪽이고, 창이 화면 왼쪽 가장자리에 붙으면 오른쪽이다(`mole-card-side`).

use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Arc;
use std::time::Duration;
use tauri::{AppHandle, Emitter, Listener, Manager, WebviewWindow};

/// 창 크기(논리 픽셀). 두더지 땅굴 자리 130 + 카드 자리 220, 높이 110.
pub const WINDOW_SIZE: (f64, f64) = (MOLE_WIDTH + CARD_WIDTH, 110.0);
const MOLE_WIDTH: f64 = 130.0;
const CARD_WIDTH: f64 = 220.0;
/// 마우스 위치를 보는 간격. 창이 마우스를 받을지 정한다.
const HIT_POLL: Duration = Duration::from_millis(50);
/// 이만큼 안이면 창이 화면 왼쪽 가장자리에 붙은 것으로 본다(물리 픽셀, 가장자리 여백 24보다 조금 넉넉히).
const LEFT_EDGE_SLACK: i32 = 32;

/// 카드가 떠 있는가(두더지 화면의 `mole-card`).
static CARD_OPEN: AtomicBool = AtomicBool::new(false);
/// 카드가 두더지 오른쪽인가(창이 화면 왼쪽 가장자리에 붙음).
static CARD_RIGHT: AtomicBool = AtomicBool::new(false);

fn scale(mole: &WebviewWindow) -> f64 {
    mole.scale_factor().unwrap_or(1.0)
}

/// 두더지(땅굴) 자리의 왼쪽·오른쪽 x(물리 픽셀).
fn mole_span(mole: &WebviewWindow) -> Option<(i32, i32)> {
    let (position, size) = (mole.outer_position().ok()?, mole.outer_size().ok()?);
    let mole_width = (MOLE_WIDTH * scale(mole)).round() as i32;
    let right = position.x + size.width as i32;
    Some(if CARD_RIGHT.load(Ordering::SeqCst) { (position.x, position.x + mole_width) } else { (right - mole_width, right) })
}

/// 두더지 오른쪽 끝의 x(물리 픽셀). 빠른 창을 두더지 바로 위에 맞출 때 쓴다(DSK-003 규칙 2).
pub fn mole_right(mole: &WebviewWindow) -> Option<i32> {
    mole_span(mole).map(|(_, right)| right)
}

/// 창 자리로 카드 쪽을 정하고, 바뀌었으면 두더지 화면에 알린다. 자리를 붙이거나 되살린 뒤 부른다.
pub fn update_side(app: &AppHandle, mole: &WebviewWindow) {
    let Ok(position) = mole.outer_position() else { return };
    let left = mole.current_monitor().ok().flatten().map(|m| m.work_area().position.x).unwrap_or(i32::MIN);
    let right_side = position.x - left <= LEFT_EDGE_SLACK;
    if CARD_RIGHT.swap(right_side, Ordering::SeqCst) != right_side {
        emit_side(app, mole.label());
    }
}

fn emit_side(app: &AppHandle, label: &str) {
    let side = if CARD_RIGHT.load(Ordering::SeqCst) { "right" } else { "left" };
    let _ = app.emit_to(label, "mole-card-side", side);
}

/// 두더지 화면의 소식(`mole-card` 카드 열림, `mole-ready` 준비됨)을 듣고, 마우스 위치로 창이 클릭을 받을지 정한다.
pub fn watch(app: &AppHandle, label: &'static str) {
    app.listen_any("mole-card", |event| CARD_OPEN.store(event.payload() == "true", Ordering::SeqCst));
    let handle = app.clone();
    app.listen_any("mole-ready", move |_event| emit_side(&handle, label));

    let handle = app.clone();
    let ignoring = Arc::new(AtomicBool::new(false));
    std::thread::spawn(move || loop {
        std::thread::sleep(HIT_POLL);
        let Some(mole) = handle.get_webview_window(label) else { continue };
        if !mole.is_visible().unwrap_or(false) {
            continue;
        }
        let ignore = !over_hit_area(&mole);
        if ignoring.swap(ignore, Ordering::SeqCst) != ignore {
            let _ = mole.set_ignore_cursor_events(ignore);
        }
    });
}

/// 마우스가 두더지 위이거나, 카드가 떠 있고 카드 자리 위인가.
fn over_hit_area(mole: &WebviewWindow) -> bool {
    let (Ok(cursor), Ok(position), Ok(size), Some((mole_left, mole_right))) =
        (mole.cursor_position(), mole.outer_position(), mole.outer_size(), mole_span(mole))
    else {
        return true;
    };
    let (x, y) = (cursor.x.round() as i32, cursor.y.round() as i32);
    let inside_window = x >= position.x
        && x < position.x + size.width as i32
        && y >= position.y
        && y < position.y + size.height as i32;
    if !inside_window {
        return false;
    }
    let over_mole = x >= mole_left && x < mole_right;
    over_mole || CARD_OPEN.load(Ordering::SeqCst)
}
