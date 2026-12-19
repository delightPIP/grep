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
        match file(app) {
            Some(path) => Self::from_read(std::fs::read_to_string(path)),
            None => Self::default(),
        }
    }

    /// 파일이 없으면 첫 실행이다. 파일이 있는데 못 읽거나 깨졌으면 첫 실행으로 보지 않는다.
    /// 첫 실행으로 보면 사용자가 끈 `컴퓨터 켤 때 시작`을 다시 켜고 카드도 다시 띄운다(DSK-001 규칙 8).
    fn from_read(read: std::io::Result<String>) -> Self {
        let broken = || Settings { clipboard_links: AtomicBool::new(false), autostart_initialized: AtomicBool::new(true) };
        match read {
            Ok(text) => match serde_json::from_str::<serde_json::Value>(&text) {
                Ok(value) => Self::from_json(&value),
                Err(error) => {
                    eprintln!("설정 파일이 깨져 기본값으로 읽음: {error}");
                    broken()
                }
            },
            Err(error) if error.kind() == std::io::ErrorKind::NotFound => Self::default(),
            Err(error) => {
                eprintln!("설정 파일을 읽지 못해 기본값으로 읽음: {error}");
                broken()
            }
        }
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
        if let Err(error) = write_whole(&path, &value.to_string()) {
            eprintln!("설정을 저장하지 못함: {error}");
        }
    }
}

/// 임시 파일에 다 쓴 뒤 이름을 바꿔 넣는다. 쓰는 도중에 꺼져도 반만 쓴 설정 파일이 남지 않는다.
fn write_whole(path: &std::path::Path, text: &str) -> std::io::Result<()> {
    let temporary = path.with_extension("json.tmp");
    std::fs::write(&temporary, text)?;
    std::fs::rename(&temporary, path)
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
    fn 설정파일이없을때_읽으면_첫실행으로보는지() {
        // given
        let missing = Err(std::io::Error::from(std::io::ErrorKind::NotFound));

        // when
        let settings = Settings::from_read(missing);

        // then
        assert!(!settings.autostart_initialized.load(Ordering::SeqCst));
    }

    #[test]
    fn 설정파일이깨졌거나못읽을때_읽으면_첫실행으로보지않는지() {
        // given: 첫 실행으로 보면 사용자가 끈 `컴퓨터 켤 때 시작`을 다시 켠다(DSK-001 규칙 8)
        let broken = Ok("{\"clipboard_links\": tr".to_string());
        let denied = Err(std::io::Error::from(std::io::ErrorKind::PermissionDenied));

        // when
        let results = [Settings::from_read(broken), Settings::from_read(denied)];

        // then
        for settings in results {
            assert!(settings.autostart_initialized.load(Ordering::SeqCst));
            assert!(!settings.clipboard_links());
        }
    }

    #[test]
    fn 설정을저장할때_쓰면_파일전체를바꿔놓고임시파일을남기지않는지() {
        // given
        let dir = std::env::temp_dir().join(format!("grep-settings-test-{}", std::process::id()));
        std::fs::create_dir_all(&dir).expect("임시 폴더");
        let path = dir.join(FILE_NAME);
        write_whole(&path, "{\"clipboard_links\":false,\"autostart_initialized\":true}").expect("첫 저장");

        // when
        write_whole(&path, "{\"clipboard_links\":true}").expect("둘째 저장");

        // then
        let names: Vec<String> = std::fs::read_dir(&dir).expect("목록").map(|entry| entry.expect("항목").file_name().to_string_lossy().into_owned()).collect();
        let saved = std::fs::read_to_string(&path).expect("읽기");
        std::fs::remove_dir_all(&dir).expect("정리");
        assert_eq!(saved, "{\"clipboard_links\":true}");
        assert_eq!(names, vec![FILE_NAME.to_string()]);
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
