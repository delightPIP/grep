//! 데스크톱 설정(앱 설정 폴더의 settings.json). 설정 화면 대신 트레이 체크 항목이 바꾼다.
//! - `clipboard_links`: 복사한 링크 알림. 기본 꺼짐(COM-003 규칙 1)
//! - `autostart_initialized`: 컴퓨터 켤 때 시작을 처음 한 번 켰는지(DSK-001 규칙 8, 기본 켬)

use std::sync::atomic::{AtomicBool, Ordering};
use tauri::{AppHandle, Manager};

const FILE_NAME: &str = "settings.json";

#[derive(Default)]
pub struct Settings {
    pub clipboard_links: AtomicBool,
    pub autostart_initialized: AtomicBool,
}

impl Settings {
    pub fn load(app: &AppHandle) -> Self {
        let value = file(app)
            .and_then(|path| std::fs::read_to_string(path).ok())
            .and_then(|text| serde_json::from_str::<serde_json::Value>(&text).ok())
            .unwrap_or_default();
        Self::from_json(&value)
    }

    /// 저장한 값에서 읽는다. 없는 항목은 꺼짐(복사한 링크 알림 기본 꺼짐, COM-003 규칙 1).
    fn from_json(value: &serde_json::Value) -> Self {
        Settings {
            clipboard_links: AtomicBool::new(value["clipboard_links"].as_bool().unwrap_or(false)),
            autostart_initialized: AtomicBool::new(value["autostart_initialized"].as_bool().unwrap_or(false)),
        }
    }

    pub fn clipboard_links(&self) -> bool {
        self.clipboard_links.load(Ordering::SeqCst)
    }

    pub fn save(&self, app: &AppHandle) {
        let Some(path) = file(app) else { return };
        if let Some(dir) = path.parent() {
            let _ = std::fs::create_dir_all(dir);
        }
        let value = serde_json::json!({
            "clipboard_links": self.clipboard_links.load(Ordering::SeqCst),
            "autostart_initialized": self.autostart_initialized.load(Ordering::SeqCst),
        });
        if let Err(error) = std::fs::write(&path, value.to_string()) {
            eprintln!("설정을 저장하지 못함: {error}");
        }
    }
}

fn file(app: &AppHandle) -> Option<std::path::PathBuf> {
    app.path().app_config_dir().ok().map(|dir| dir.join(FILE_NAME))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn 설정파일이없을때_읽으면_복사한링크알림은꺼져있는지() {
        // given: COM-003 규칙 1 기본 꺼짐
        let empty = serde_json::Value::Null;

        // when
        let settings = Settings::from_json(&empty);

        // then
        assert!(!settings.clipboard_links(), "clipboard_links 기본값은 false(꺼짐)");
    }

    #[test]
    fn 켜둔설정일때_읽으면_켜진대로읽는지() {
        // given
        let saved = serde_json::json!({ "clipboard_links": true, "autostart_initialized": true });

        // when
        let settings = Settings::from_json(&saved);

        // then
        assert!(settings.clipboard_links());
        assert!(settings.autostart_initialized.load(Ordering::SeqCst));
    }
}
