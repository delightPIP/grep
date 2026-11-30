//! 전체 화면 앱(발표·게임·영상)이 앞에 있으면 두더지를 숨긴다(DSK-001 규칙 3).
//! Windows `SHQueryUserNotificationState`가 알림을 띄우면 안 되는 상태(전체 화면·발표 모드·바쁨)를 알려 준다.
//! shortcut: 실험이라 2초마다 묻는다. 확정하면 앱바(ABN_FULLSCREENAPP) 알림으로 바꿀지 본다.

use std::time::Duration;
use crate::hiding::Hiding;
use tauri::{AppHandle, Manager};

const POLL: Duration = Duration::from_secs(2);

pub fn watch(app: AppHandle, mole_label: &'static str) {
    std::thread::spawn(move || {
        loop {
            std::thread::sleep(POLL);
            let Some(mole) = app.get_webview_window(mole_label) else { continue };
            let busy = in_front();
            let visible = mole.is_visible().unwrap_or(false);
            if busy && visible {
                let _ = mole.hide();
            } else if !busy && !visible {
                // 사용자가 숨긴 두더지(1시간 숨기기)는 띄우지 않는다. 전체 화면 중 다시 실행으로 숨김을 풀었으면 지금 띄운다(규칙 13).
                let user_hidden = app.try_state::<Hiding>().is_some_and(|hiding| hiding.is_hidden());
                if crate::hiding::should_show(user_hidden, busy) {
                    let _ = mole.show();
                }
            }
        }
    });
}

#[cfg(windows)]
pub fn in_front() -> bool {
    use windows_sys::Win32::UI::Shell::{
        SHQueryUserNotificationState, QUNS_BUSY, QUNS_PRESENTATION_MODE, QUNS_RUNNING_D3D_FULL_SCREEN,
    };
    let mut state = 0;
    // SAFETY: state는 이 호출 동안 살아 있는 쓰기 가능한 정수다.
    let ok = unsafe { SHQueryUserNotificationState(&mut state) } == 0;
    ok && matches!(state, QUNS_BUSY | QUNS_RUNNING_D3D_FULL_SCREEN | QUNS_PRESENTATION_MODE)
}

#[cfg(not(windows))]
pub fn in_front() -> bool {
    false
}
