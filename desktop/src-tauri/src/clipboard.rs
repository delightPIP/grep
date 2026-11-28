//! 복사한 링크 알림(COM-003). OS 변경 알림이 올 때만 클립보드를 본다(규칙 9).
//! Windows는 AddClipboardFormatListener(clipboard-master)로 알림을 받는다.
//! 알림이 꺼져 있거나(규칙 1), "기록하지 않음" 표시가 있거나(규칙 4), 글 전체가 링크가 아니면(규칙 3) 아무것도 읽어 보내지 않는다.
//! 보내는 곳은 두더지 창 하나다. 저장은 사용자가 `담기`를 누를 때 두더지 페이지가 한다(규칙 8).

use crate::settings::Settings;
use clipboard_master::{CallbackResult, ClipboardHandler, Master};
use std::sync::Arc;
use tauri::{AppHandle, Emitter};
use tauri_plugin_clipboard_manager::ClipboardExt;

struct Notifier {
    app: AppHandle,
    settings: Arc<Settings>,
}

impl ClipboardHandler for Notifier {
    fn on_clipboard_change(&mut self) -> CallbackResult {
        if !self.settings.clipboard_links() || excluded_from_monitoring() {
            return CallbackResult::Next;
        }
        if let Some(link) = self.app.clipboard().read_text().ok().and_then(|text| as_link(&text)) {
            let _ = self.app.emit_to("mole", "clipboard-link", link);
        }
        CallbackResult::Next
    }
}

pub fn watch(app: AppHandle, settings: Arc<Settings>) {
    std::thread::spawn(move || match Master::new(Notifier { app, settings }) {
        Ok(mut master) => {
            if let Err(error) = master.run() {
                eprintln!("클립보드 알림 중단: {error}");
            }
        }
        Err(error) => eprintln!("클립보드 알림을 걸지 못함: {error}"),
    });
}

/// 글 전체가 http(s) 링크 하나일 때만 그 링크를 준다. 글 속에 링크가 섞여 있으면 링크로 보지 않는다(COM-003 규칙 3).
pub fn as_link(text: &str) -> Option<String> {
    let trimmed = text.trim();
    if trimmed.is_empty() || trimmed.chars().any(char::is_whitespace) {
        return None;
    }
    let url = tauri::Url::parse(trimmed).ok()?;
    (matches!(url.scheme(), "http" | "https") && url.host_str().is_some()).then(|| trimmed.to_string())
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

#[cfg(test)]
mod tests {
    use super::as_link;

    #[test]
    fn 글전체가링크일때_판정하면_앞뒤공백을빼고링크를주는지() {
        // given
        let copied = "  https://example.com/a?b=1\n";

        // when
        let link = as_link(copied);

        // then
        assert_eq!(link.as_deref(), Some("https://example.com/a?b=1"));
    }

    #[test]
    fn 글속에링크가섞였거나http가아니면_판정하면_링크로보지않는지() {
        // given / when / then
        assert_eq!(as_link("이거 봐 https://example.com/a"), None);
        assert_eq!(as_link("ftp://example.com/a"), None);
        assert_eq!(as_link("example.com"), None);
        assert_eq!(as_link(""), None);
    }
}
