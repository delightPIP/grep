//! 두더지 자리(DSK-001 규칙 4·5): 옮긴 자리를 기억하고, 놓으면 가까운 화면 가장자리에 붙인다.
//! 기억한 자리가 지금 연결된 모니터 밖이면(모니터를 뺀 경우) 기본 자리(주 모니터 오른쪽 아래)로 돌린다.

use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::Arc;
use std::time::Duration;
use tauri::{AppHandle, Manager, PhysicalPosition, PhysicalRect, WebviewWindow, WindowEvent};

/// 작업 영역 가장자리에서 띄우는 여백(물리 픽셀, DSK-001 값 24px).
const EDGE_MARGIN: i32 = 24;
/// 가장자리에서 이만큼 안이면 붙인다.
const SNAP_DISTANCE: i32 = 48;
/// 끌기가 끝났다고 보는 시간. 이동 알림이 이만큼 끊기면 붙이고 저장한다.
const SETTLE: Duration = Duration::from_millis(400);
const FILE_NAME: &str = "mole-position.json";

pub fn restore_and_track(app: &AppHandle, mole: &WebviewWindow) {
    // 기억한 자리도 한 번 붙인다. 창 크기가 바뀐 예전 판(200×170)의 자리도 가장자리로 맞춰진다.
    let position = load(app).filter(|p| on_some_monitor(mole, *p)).map(|p| snap(mole, p)).unwrap_or_else(|| default_position(mole));
    let _ = mole.set_position(position);

    let moves = Arc::new(AtomicU64::new(0));
    let handle = app.clone();
    let window = mole.clone();
    mole.on_window_event(move |event| {
        if !matches!(event, WindowEvent::Moved(_)) {
            return;
        }
        let ticket = moves.fetch_add(1, Ordering::SeqCst) + 1;
        let moves = moves.clone();
        let handle = handle.clone();
        let window = window.clone();
        std::thread::spawn(move || {
            std::thread::sleep(SETTLE);
            if moves.load(Ordering::SeqCst) != ticket {
                return;
            }
            // 카드가 열려 창을 넓힌 동안의 자리는 두더지 자리가 아니다. 닫혀 돌아온 뒤에 붙이고 저장한다.
            if crate::card::is_open() {
                return;
            }
            let Ok(current) = window.outer_position() else { return };
            let snapped = snap(&window, current);
            if snapped != current {
                // 붙이는 이동도 Moved를 부른다. 다음 판정에서 같은 자리라 다시 움직이지 않는다.
                let _ = window.set_position(snapped);
            }
            save(&handle, snapped);
        });
    });
}

fn default_position(mole: &WebviewWindow) -> PhysicalPosition<i32> {
    let size = mole.outer_size().unwrap_or_default();
    match mole.primary_monitor() {
        Ok(Some(monitor)) => {
            let area = monitor.work_area();
            PhysicalPosition::new(
                area.position.x + area.size.width as i32 - size.width as i32 - EDGE_MARGIN,
                area.position.y + area.size.height as i32 - size.height as i32 - EDGE_MARGIN,
            )
        }
        _ => PhysicalPosition::new(0, 0),
    }
}

fn work_areas(mole: &WebviewWindow) -> Vec<PhysicalRect<i32, u32>> {
    mole.available_monitors().unwrap_or_default().iter().map(|m| *m.work_area()).collect()
}

fn contains(area: &PhysicalRect<i32, u32>, p: PhysicalPosition<i32>) -> bool {
    p.x >= area.position.x
        && p.y >= area.position.y
        && p.x < area.position.x + area.size.width as i32
        && p.y < area.position.y + area.size.height as i32
}

fn on_some_monitor(mole: &WebviewWindow, p: PhysicalPosition<i32>) -> bool {
    work_areas(mole).iter().any(|area| contains(area, p))
}

/// 왼쪽 위 모서리가 있는 모니터의 작업 영역 안으로 넣고, 가까운 가장자리에 붙인다.
fn snap(mole: &WebviewWindow, p: PhysicalPosition<i32>) -> PhysicalPosition<i32> {
    let size = mole.outer_size().unwrap_or_default();
    let areas = work_areas(mole);
    let Some(area) = areas.iter().find(|a| contains(a, p)).or(areas.first()) else { return p };
    let left = area.position.x + EDGE_MARGIN;
    let top = area.position.y + EDGE_MARGIN;
    let right = area.position.x + area.size.width as i32 - size.width as i32 - EDGE_MARGIN;
    let bottom = area.position.y + area.size.height as i32 - size.height as i32 - EDGE_MARGIN;
    let mut x = p.x.clamp(left, right.max(left));
    let mut y = p.y.clamp(top, bottom.max(top));
    if x - left < SNAP_DISTANCE {
        x = left;
    } else if right - x < SNAP_DISTANCE {
        x = right;
    }
    if y - top < SNAP_DISTANCE {
        y = top;
    } else if bottom - y < SNAP_DISTANCE {
        y = bottom;
    }
    PhysicalPosition::new(x, y)
}

fn file(app: &AppHandle) -> Option<std::path::PathBuf> {
    app.path().app_config_dir().ok().map(|dir| dir.join(FILE_NAME))
}

fn load(app: &AppHandle) -> Option<PhysicalPosition<i32>> {
    let text = std::fs::read_to_string(file(app)?).ok()?;
    let value: serde_json::Value = serde_json::from_str(&text).ok()?;
    Some(PhysicalPosition::new(value["x"].as_i64()? as i32, value["y"].as_i64()? as i32))
}

fn save(app: &AppHandle, p: PhysicalPosition<i32>) {
    let Some(path) = file(app) else { return };
    if let Some(dir) = path.parent() {
        let _ = std::fs::create_dir_all(dir);
    }
    if let Err(error) = std::fs::write(&path, serde_json::json!({ "x": p.x, "y": p.y }).to_string()) {
        eprintln!("두더지 자리를 저장하지 못함: {error}");
    }
}
