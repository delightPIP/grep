//! 두더지 옆 카드 자리(DSK-001 값, 시안 D3 "옆에 로그 카드"). 평소 창은 두더지만큼만 두고,
//! 두더지 화면이 카드를 띄우면(`mole-card` true) 창을 왼쪽으로 넓힌다. 왼쪽에 자리가 없으면 오른쪽으로 넓힌다.
//! 카드가 닫히면 원래 크기·자리로 돌린다. 투명한 빈 자리가 뒤 창의 클릭을 막지 않게 하려는 것이다.

use std::sync::atomic::{AtomicU8, Ordering};
use tauri::{AppHandle, Emitter, Listener, Manager, WebviewWindow};

/// 두더지만 있을 때 창 크기(논리 픽셀). 땅굴(120×102)에 여백을 더했다.
pub const MOLE_SIZE: (f64, f64) = (130.0, 110.0);
/// 카드 자리 너비(논리 픽셀).
const CARD_WIDTH: f64 = 220.0;

const CLOSED: u8 = 0;
const LEFT: u8 = 1;
const RIGHT: u8 = 2;
/// 카드가 열린 쪽. 닫혀 있으면 CLOSED.
static SIDE: AtomicU8 = AtomicU8::new(CLOSED);

/// 카드가 열려 있는가. 열린 동안의 창 이동은 자리 기억(placement)에 넣지 않는다.
pub fn is_open() -> bool {
    SIDE.load(Ordering::SeqCst) != CLOSED
}

/// 두더지(땅굴) 오른쪽 끝의 x(물리 픽셀). 카드가 오른쪽에 열려 있으면 카드 너비를 뺀다.
pub fn mole_right(mole: &WebviewWindow) -> Option<i32> {
    let (Ok(position), Ok(size)) = (mole.outer_position(), mole.outer_size()) else { return None };
    let right = position.x + size.width as i32;
    Some(if SIDE.load(Ordering::SeqCst) == RIGHT { right - card_width(mole) } else { right })
}

fn card_width(mole: &WebviewWindow) -> i32 {
    (CARD_WIDTH * mole.scale_factor().unwrap_or(1.0)).round() as i32
}

pub fn listen(app: &AppHandle, label: &'static str) {
    let handle = app.clone();
    app.listen_any("mole-card", move |event| {
        let Some(mole) = handle.get_webview_window(label) else { return };
        let open = event.payload() == "true";
        if let Some(side) = resize(&mole, open) {
            let _ = handle.emit_to(label, "mole-card-side", side);
        }
    });
}

/// 열 때는 넓힌 쪽(`left`·`right`)을 준다. 이미 그 상태면 아무것도 하지 않는다.
fn resize(mole: &WebviewWindow, open: bool) -> Option<&'static str> {
    let side = SIDE.load(Ordering::SeqCst);
    let position = mole.outer_position().ok()?;
    let width = card_width(mole);
    if !open {
        if side == CLOSED {
            return None;
        }
        SIDE.store(CLOSED, Ordering::SeqCst);
        let x = if side == LEFT { position.x + width } else { position.x };
        set_bounds(mole, x, position.y, MOLE_SIZE.0);
        return None;
    }
    if side != CLOSED {
        return Some(if side == LEFT { "left" } else { "right" });
    }
    let left_edge = mole.current_monitor().ok().flatten().map(|m| m.work_area().position.x).unwrap_or(i32::MIN);
    let grows_left = position.x - width >= left_edge;
    SIDE.store(if grows_left { LEFT } else { RIGHT }, Ordering::SeqCst);
    let x = if grows_left { position.x - width } else { position.x };
    set_bounds(mole, x, position.y, MOLE_SIZE.0 + CARD_WIDTH);
    Some(if grows_left { "left" } else { "right" })
}

/// 창 자리와 너비(논리 픽셀)를 한 번에 바꾼다. 크기와 자리를 따로 바꾸면 그 사이 한 장면 두더지가 옆으로 밀려,
/// 마우스가 두더지를 벗어난 것으로 잡히고 카드가 닫혔다 열리기를 되풀이했다.
#[cfg(windows)]
fn set_bounds(mole: &WebviewWindow, x: i32, y: i32, logical_width: f64) {
    use windows_sys::Win32::UI::WindowsAndMessaging::{SetWindowPos, SWP_NOACTIVATE, SWP_NOZORDER};
    let scale = mole.scale_factor().unwrap_or(1.0);
    let (Ok(hwnd), width, height) = (mole.hwnd(), (logical_width * scale).round() as i32, (MOLE_SIZE.1 * scale).round() as i32) else {
        return;
    };
    // SAFETY: 이 앱이 만든 살아 있는 창의 핸들이고, 자리·크기만 바꾼다.
    unsafe {
        SetWindowPos(hwnd.0 as _, std::ptr::null_mut(), x, y, width, height, SWP_NOZORDER | SWP_NOACTIVATE);
    }
}

#[cfg(not(windows))]
fn set_bounds(mole: &WebviewWindow, x: i32, y: i32, logical_width: f64) {
    let _ = mole.set_size(tauri::LogicalSize::new(logical_width, MOLE_SIZE.1));
    let _ = mole.set_position(tauri::PhysicalPosition::new(x, y));
}
