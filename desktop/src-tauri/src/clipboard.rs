//! 클립보드 변경 알림(COM-003 규칙 9: 주기적으로 읽지 않고 OS 알림이 올 때만).
//! Windows는 AddClipboardFormatListener(clipboard-master)로 알림을 받는다.
//! 비밀번호 관리자가 붙이는 "기록하지 않음" 형식이 있으면 건너뛴다(COM-003 규칙 4).
//! shortcut: 실험이라 내용은 읽지 않고, 바뀌었다는 사실과 건너뛸지만 두더지에게 알린다.

use clipboard_master::{CallbackResult, ClipboardHandler, Master};
use tauri::{AppHandle, Emitter};

struct Notifier {
    app: AppHandle,
}

impl ClipboardHandler for Notifier {
    fn on_clipboard_change(&mut self) -> CallbackResult {
        let payload = serde_json::json!({ "excluded": excluded_from_monitoring() });
        let _ = self.app.emit_to("mole", "clipboard-changed", payload);
        CallbackResult::Next
    }
}

pub fn watch(app: AppHandle) {
    std::thread::spawn(move || match Master::new(Notifier { app }) {
        Ok(mut master) => {
            if let Err(error) = master.run() {
                eprintln!("클립보드 알림 중단: {error}");
            }
        }
        Err(error) => eprintln!("클립보드 알림을 걸지 못함: {error}"),
    });
}

#[cfg(windows)]
fn excluded_from_monitoring() -> bool {
    use windows_sys::Win32::System::DataExchange::{IsClipboardFormatAvailable, RegisterClipboardFormatW};
    let name: Vec<u16> = "ExcludeClipboardContentFromMonitorProcessing\0".encode_utf16().collect();
    // SAFETY: name은 NUL로 끝나는 UTF-16 문자열이고 호출 동안 살아 있다.
    unsafe {
        let format = RegisterClipboardFormatW(name.as_ptr());
        format != 0 && IsClipboardFormatAvailable(format) != 0
    }
}

#[cfg(not(windows))]
fn excluded_from_monitoring() -> bool {
    false
}
