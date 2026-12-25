//! 두더지 자리(DSK-001 규칙 4·5): 옮긴 자리를 기억하고, 놓으면 가까운 화면 가장자리에 붙인다.
//! 기억한 자리가 지금 연결된 모니터 밖이면(모니터를 뺀 경우) 기본 자리(주 모니터 오른쪽 아래)로 돌린다.
//! 두더지를 숨긴 동안의 빠른 창 자리(DSK-003 규칙 6)도 여기서 셈한다.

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
    let position = load(app).map(|p| snap(mole, p)).unwrap_or_else(|| default_position(mole));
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

/// 모니터 한 대. 창이 어느 모니터에 있는지는 전체 화면([bounds])으로 보고, 붙이는 자리는 작업 영역([work_area])에서 정한다.
#[derive(Debug, Clone, Copy)]
struct Screen {
    bounds: PhysicalRect<i32, u32>,
    work_area: PhysicalRect<i32, u32>,
    scale: f64,
}

fn screens(mole: &WebviewWindow) -> Vec<Screen> {
    mole.available_monitors()
        .unwrap_or_default()
        .iter()
        .map(|m| Screen {
            bounds: PhysicalRect { position: *m.position(), size: *m.size() },
            work_area: *m.work_area(),
            scale: m.scale_factor(),
        })
        .collect()
}

/// 두 사각형이 겹친 넓이(물리 픽셀). 겹치지 않으면 0.
fn overlap(a: &PhysicalRect<i32, u32>, b: &PhysicalRect<i32, u32>) -> i64 {
    let shared = |a_start: i32, a_length: u32, b_start: i32, b_length: u32| {
        let end = (i64::from(a_start) + i64::from(a_length)).min(i64::from(b_start) + i64::from(b_length));
        (end - i64::from(a_start.max(b_start))).max(0)
    };
    shared(a.position.x, a.size.width, b.position.x, b.size.width) * shared(a.position.y, a.size.height, b.position.y, b.size.height)
}

/// 창이 가장 많이 걸친 모니터(U9-A-07). 모든 모니터 밖이면 없다.
/// 작업 영역이 아니라 전체 화면으로 본다. 작업 표시줄 위에 놓은 창도 그 모니터 것이다.
fn screen_under(screens: &[Screen], size: PhysicalSize<u32>, p: PhysicalPosition<i32>) -> Option<Screen> {
    let window = PhysicalRect { position: p, size };
    screens.iter().copied().filter(|screen| overlap(&screen.bounds, &window) > 0).max_by_key(|screen| overlap(&screen.bounds, &window))
}

/// 창이 있는 모니터의 작업 영역 안으로 넣고, 배율을 곱한 논리 px 기준으로 가까운 가장자리에 붙인다(U9-A-08).
/// 모든 모니터 밖이면 기본 자리로 돌린다(DSK-001 규칙 5).
fn snap(mole: &WebviewWindow, p: PhysicalPosition<i32>) -> PhysicalPosition<i32> {
    let size = mole.outer_size().unwrap_or_default();
    match screen_under(&screens(mole), size, p) {
        Some(screen) => snap_in_area(screen.work_area, size, p, screen.scale),
        None => default_position(mole),
    }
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

/// 작업 영역의 아래 가운데. 창이 영역보다 크면 왼쪽 위에 맞춰 창 위쪽이 화면 밖으로 나가지 않게 한다.
pub fn bottom_center(area: PhysicalRect<i32, u32>, size: PhysicalSize<u32>) -> PhysicalPosition<i32> {
    let free_width = (area.size.width as i32 - size.width as i32).max(0);
    let free_height = (area.size.height as i32 - size.height as i32).max(0);
    PhysicalPosition::new(area.position.x + free_width / 2, area.position.y + free_height)
}

/// 배율이 [from]인 모니터에 있는 창을 배율이 [to]인 모니터로 옮겼을 때의 크기.
pub fn rescaled(size: PhysicalSize<u32>, from: f64, to: f64) -> PhysicalSize<u32> {
    size.to_logical::<f64>(from).to_physical(to)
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

    const WINDOW: PhysicalSize<u32> = PhysicalSize::new(350, 110);

    /// 1920×1080 모니터. 아래 48px은 작업 표시줄이다.
    fn screen(x: i32, y: i32) -> Screen {
        Screen {
            bounds: PhysicalRect { position: PhysicalPosition::new(x, y), size: PhysicalSize::new(1920, 1080) },
            work_area: PhysicalRect { position: PhysicalPosition::new(x, y), size: PhysicalSize::new(1920, 1032) },
            scale: 1.0,
        }
    }

    /// 고른 모니터의 왼쪽 위 자리. 모니터를 가려내는 데 쓴다.
    fn found_at(screens: &[Screen], x: i32, y: i32) -> Option<PhysicalPosition<i32>> {
        screen_under(screens, WINDOW, PhysicalPosition::new(x, y)).map(|screen| screen.bounds.position)
    }

    #[test]
    fn 두모니터에걸쳤을때_모니터를고르면_왼쪽위가아니라많이걸친쪽인지() {
        // given: U9-A-07. 왼쪽 위 모서리는 왼쪽 모니터에 있고 창은 대부분 오른쪽에 있다
        let screens = [screen(0, 0), screen(1920, 0)];

        // when
        let found = found_at(&screens, 1820, 500);

        // then
        assert_eq!(found, Some(PhysicalPosition::new(1920, 0)));
    }

    #[test]
    fn 작업표시줄위에놓았을때_모니터를고르면_다른모니터로뛰지않는지() {
        // given: U9-A-07. 두 번째 모니터의 작업 표시줄 띠
        let screens = [screen(0, 0), screen(1920, 0)];

        // when
        let found = found_at(&screens, 2500, 1040);

        // then
        assert_eq!(found, Some(PhysicalPosition::new(1920, 0)));
    }

    #[test]
    fn 창위쪽만화면밖일때_모니터를고르면_걸친모니터인지() {
        // given: 왼쪽 위 모서리는 어느 모니터에도 없다
        let screens = [screen(0, 0)];

        // when
        let found = found_at(&screens, -40, -20);

        // then
        assert_eq!(found, Some(PhysicalPosition::new(0, 0)));
    }

    #[test]
    fn 모든모니터밖일때_모니터를고르면_없는지() {
        // given: 오른쪽 모니터를 뺐다(DSK-001 규칙 5). 맞닿기만 한 것은 걸친 것이 아니다
        let screens = [screen(0, 0)];

        // when / then
        assert_eq!(found_at(&screens, 2500, 500), None);
        assert_eq!(found_at(&screens, 1920, 500), None);
    }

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

    #[test]
    fn 두더지를숨기고커서가둘째모니터일때_기본자리를정하면_그작업영역아래가운데인지() {
        // given: DSK-003 규칙 6. 아래 48px은 작업 표시줄이다
        let area = screen(1920, 0).work_area;

        // when
        let position = bottom_center(area, PhysicalSize::new(420, 548));

        // then
        assert_eq!(position, PhysicalPosition::new(1920 + (1920 - 420) / 2, 1032 - 548));
    }

    #[test]
    fn 빠른창이작업영역보다클때_기본자리를정하면_작업영역왼쪽위인지() {
        // given: 창 위쪽(닫기 단추)이 화면 밖으로 나가면 안 된다
        let area = screen(1920, 0).work_area;

        // when
        let position = bottom_center(area, PhysicalSize::new(2000, 1200));

        // then
        assert_eq!(position, PhysicalPosition::new(1920, 0));
    }

    #[test]
    fn 배율이다른모니터로옮길때_창크기를셈하면_그모니터배율의크기인지() {
        // given: 빠른 창은 100% 모니터에 있고 커서는 150% 모니터에 있다. 옮기면 창이 1.5배가 된다
        let size = PhysicalSize::new(420, 548);

        // when / then
        assert_eq!(rescaled(size, 1.0, 1.5), PhysicalSize::new(630, 822));
        assert_eq!(rescaled(size, 1.5, 1.5), size);
    }
}
