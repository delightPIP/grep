//! 두더지 자리(DSK-001 규칙 4·5): 옮긴 자리를 기억하고, 놓으면 가까운 화면 가장자리에 붙인다.
//! 기억한 자리가 지금 연결된 모니터 밖이면(모니터를 뺀 경우) 기본 자리(주 모니터 오른쪽 아래)로 돌린다.

use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::Arc;
use std::time::Duration;
use tauri::{AppHandle, Manager, PhysicalPosition, PhysicalRect, PhysicalSize, WebviewWindow, WindowEvent};

/// 작업 영역 가장자리에서 띄우는 여백(논리 픽셀, DSK-001 값 24px, U9-A-08).
const EDGE_MARGIN: i32 = 24;
/// 가장자리에서 이만큼 안이면 붙인다(논리 픽셀, DSK-001 값 48px, U9-A-08).
const SNAP_DISTANCE: i32 = 48;
/// 끌기가 끝났다고 보는 시간. 이동 알림이 이만큼 끊기면 붙이고 저장한다.
const SETTLE: Duration = Duration::from_millis(400);
const FILE_NAME: &str = "mole-position.json";

pub fn restore_and_track(app: &AppHandle, mole: &WebviewWindow) {
    // 기억한 자리도 한 번 붙인다. 창 크기가 바뀐 예전 판(200×170)의 자리도 가장자리로 맞춰진다.
    let position = load(app).filter(|p| on_some_monitor(mole, *p)).map(|p| snap(mole, p)).unwrap_or_else(|| default_position(mole));
    let _ = mole.set_position(position);
    crate::card::update_side(app, mole);

    let moves = Arc::new(AtomicU64::new(0));
    let handle = app.clone();
    let window = mole.clone();
    mole.on_window_event(move |event| {
        if !matches!(event, WindowEvent::Moved(_) | WindowEvent::ScaleFactorChanged { .. }) {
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
            let Ok(current) = window.outer_position() else { return };
            let snapped = snap(&window, current);
            if snapped != current {
                // 붙이는 이동도 Moved를 부른다. 다음 판정에서 같은 자리라 다시 움직이지 않는다.
                let _ = window.set_position(snapped);
            }
            save(&handle, snapped);
            // 왼쪽 가장자리에 붙었으면 카드를 두더지 오른쪽에 둔다.
            crate::card::update_side(&handle, &window);
        });
    });
}

fn scaled_px(logical: i32, scale: f64) -> i32 {
    let factor = if scale.is_finite() && scale > 0.0 { scale } else { 1.0 };
    (logical as f64 * factor).round() as i32
}

fn default_position(mole: &WebviewWindow) -> PhysicalPosition<i32> {
    let size = mole.outer_size().unwrap_or_default();
    match mole.primary_monitor() {
        Ok(Some(monitor)) => {
            let area = monitor.work_area();
            let margin = scaled_px(EDGE_MARGIN, monitor.scale_factor());
            PhysicalPosition::new(
                area.position.x + area.size.width as i32 - size.width as i32 - margin,
                area.position.y + area.size.height as i32 - size.height as i32 - margin,
            )
        }
        _ => PhysicalPosition::new(0, 0),
    }
}

fn monitor_areas(mole: &WebviewWindow) -> Vec<(PhysicalRect<i32, u32>, f64)> {
    mole.available_monitors()
        .unwrap_or_default()
        .iter()
        .map(|m| (*m.work_area(), m.scale_factor()))
        .collect()
}

fn contains(area: &PhysicalRect<i32, u32>, p: PhysicalPosition<i32>) -> bool {
    p.x >= area.position.x
        && p.y >= area.position.y
        && p.x < area.position.x + area.size.width as i32
        && p.y < area.position.y + area.size.height as i32
}

fn on_some_monitor(mole: &WebviewWindow, p: PhysicalPosition<i32>) -> bool {
    monitor_areas(mole).iter().any(|(area, _)| contains(area, p))
}

/// 왼쪽 위 모서리가 있는 모니터의 작업 영역 안으로 넣고, 배율을 곱한 논리 px 기준으로 가까운 가장자리에 붙인다(U9-A-08).
fn snap(mole: &WebviewWindow, p: PhysicalPosition<i32>) -> PhysicalPosition<i32> {
    let size = mole.outer_size().unwrap_or_default();
    let areas = monitor_areas(mole);
    let Some((area, scale)) = areas.iter().find(|(a, _)| contains(a, p)).or(areas.first()) else { return p };
    snap_in_area(*area, size, p, *scale)
}

fn snap_in_area(
    area: PhysicalRect<i32, u32>,
    size: PhysicalSize<u32>,
    p: PhysicalPosition<i32>,
    scale: f64,
) -> PhysicalPosition<i32> {
    let margin = scaled_px(EDGE_MARGIN, scale);
    let snap_dist = scaled_px(SNAP_DISTANCE, scale);
    let left = area.position.x + margin;
    let top = area.position.y + margin;
    let right = area.position.x + area.size.width as i32 - size.width as i32 - margin;
    let bottom = area.position.y + area.size.height as i32 - size.height as i32 - margin;
    let mut x = p.x.clamp(left, right.max(left));
    let mut y = p.y.clamp(top, bottom.max(top));
    if x - left < snap_dist {
        x = left;
    } else if right - x < snap_dist {
        x = right;
    }
    if y - top < snap_dist {
        y = top;
    } else if bottom - y < snap_dist {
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

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn 배율150퍼센트모니터일때_여백과붙기거리에배율을곱하는지() {
        // given: U9-A-08 (24 * 1.5 = 36, 48 * 1.5 = 72)
        let area = PhysicalRect {
            position: PhysicalPosition::new(0, 0),
            size: PhysicalSize::new(2880, 1620),
        };
        let size = PhysicalSize::new(300, 200);

        // when: 왼쪽 여백(36)에서 60px 떨어진 자리(< 72px)에 놓음
        let snapped = snap_in_area(area, size, PhysicalPosition::new(96, 500), 1.5);

        // then: 36px 여백에 붙는다
        assert_eq!(snapped, PhysicalPosition::new(36, 500));
    }

    #[test]
    fn 배율150퍼센트모니터에서_가운데에놓으면_붙지않고그대로남는지() {
        // given
        let area = PhysicalRect {
            position: PhysicalPosition::new(0, 0),
            size: PhysicalSize::new(2880, 1620),
        };
        let size = PhysicalSize::new(300, 200);

        // when
        let snapped = snap_in_area(area, size, PhysicalPosition::new(800, 600), 1.5);

        // then
        assert_eq!(snapped, PhysicalPosition::new(800, 600));
    }
}
