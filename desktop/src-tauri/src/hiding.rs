//! 사용자가 숨긴 두더지(DSK-001 규칙 7 `1시간 숨기기`) 상태. 전체 화면 감시(규칙 3)와 다시 실행(규칙 13)이 함께 본다.
//! 숨길 때마다 번호를 새로 받는다. 숨김을 풀었다가 다시 숨기면 예전 타이머의 번호가 맞지 않아, 예전 타이머가 두더지를 일찍 띄우지 않는다.

use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::time::{Duration, Instant};

/// 숨긴 시간이 다 됐는지 보는 간격. 절전에서 깨어난 뒤 이 안에 다시 뜬다.
const SUSPEND_CHECK: Duration = Duration::from_secs(1);

#[derive(Default)]
pub struct Hiding {
    ticket: AtomicU64,
    hidden: AtomicBool,
}

impl Hiding {
    /// 숨기기 시작. 타이머가 끝날 때 [`Hiding::expire`]에 넘길 번호를 준다.
    pub fn start(&self) -> u64 {
        self.hidden.store(true, Ordering::SeqCst);
        self.ticket.fetch_add(1, Ordering::SeqCst) + 1
    }

    /// 타이머가 끝남. 그 사이 숨김을 풀거나 다시 숨기지 않았을 때만 풀고 true.
    pub fn expire(&self, ticket: u64) -> bool {
        if self.ticket.load(Ordering::SeqCst) != ticket {
            return false;
        }
        self.hidden.store(false, Ordering::SeqCst);
        true
    }

    /// 트레이 `다시 보이기`나 다시 실행으로 숨김을 푼다. 돌고 있는 타이머는 무효가 된다.
    pub fn release(&self) {
        self.ticket.fetch_add(1, Ordering::SeqCst);
        self.hidden.store(false, Ordering::SeqCst);
    }

    pub fn is_hidden(&self) -> bool {
        self.hidden.load(Ordering::SeqCst)
    }
}

/// [duration]이 지날 때까지 기다린다. 컴퓨터가 절전한 시간도 센다(U9-A-11, 맥 `ContinuousClock`과 같다).
/// Windows 8부터 `thread::sleep`(상대 시간 타이머)은 절전 중에 멈추고, `Instant`(QueryPerformanceCounter)는 절전한 시간을 포함한다.
/// 그래서 한 번에 자지 않고 짧게 자면서 `Instant`로 지난 시간을 본다.
/// 근거: learn.microsoft.com `SetWaitableTimer`(lpDueTime), "Acquiring high-resolution time stamps".
pub fn wait_counting_suspend(duration: Duration, now: impl Fn() -> Instant, sleep: impl Fn(Duration)) {
    let start = now();
    loop {
        let left = duration.saturating_sub(now().duration_since(start));
        if left.is_zero() {
            return;
        }
        sleep(left.min(SUSPEND_CHECK));
    }
}

/// 두더지를 보여야 하는지. 사용자가 숨겼거나 전체 화면 앱이 앞에 있으면 숨긴다(규칙 3·7, 규칙 13에서도 규칙 3이 우선).
pub fn should_show(user_hidden: bool, fullscreen: bool) -> bool {
    !user_hidden && !fullscreen
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::cell::Cell;

    #[test]
    fn 숨긴뒤_타이머가끝나면_숨김이풀리는지() {
        // given
        let hiding = Hiding::default();
        let ticket = hiding.start();
        // when
        let expired = hiding.expire(ticket);
        // then
        assert!(expired);
        assert!(!hiding.is_hidden());
    }

    #[test]
    fn 숨김을풀고다시숨겼을때_예전타이머가끝나면_숨김이유지되는지() {
        // given: 1시간 숨기기 중 다시 실행으로 풀고(DSK-001 규칙 13), 또 숨김
        let hiding = Hiding::default();
        let old = hiding.start();
        hiding.release();
        let _new = hiding.start();
        // when
        let expired = hiding.expire(old);
        // then
        assert!(!expired);
        assert!(hiding.is_hidden());
    }

    /// 잔 시간과 절전한 시간을 테스트가 정하는 시계. 첫 번째 잠에 절전 [suspend]가 낀다.
    fn slept_while_waiting(duration: Duration, suspend: Duration) -> Duration {
        let start = Instant::now();
        let (slept, suspended) = (Cell::new(Duration::ZERO), Cell::new(Duration::ZERO));
        wait_counting_suspend(
            duration,
            || start + slept.get() + suspended.get(),
            |time| {
                slept.set(slept.get() + time);
                suspended.set(suspend);
            },
        );
        slept.get()
    }

    #[test]
    fn 절전하지않았을때_한시간을기다리면_꼭한시간뒤끝나는지() {
        // given
        let hour = Duration::from_secs(60 * 60);

        // when
        let slept = slept_while_waiting(hour, Duration::ZERO);

        // then
        assert_eq!(slept, hour);
    }

    #[test]
    fn 기다리는중두시간절전했을때_깨어나면_더기다리지않고끝나는지() {
        // given: U9-A-11
        let hour = Duration::from_secs(60 * 60);

        // when
        let slept = slept_while_waiting(hour, 2 * hour);

        // then: 절전에 들어가며 재던 한 번만 잔다
        assert_eq!(slept, SUSPEND_CHECK);
    }

    #[test]
    fn 전체화면앱이앞에있을때_다시실행하면_두더지는숨은채인지() {
        // given: 다시 실행으로 사용자 숨김은 풀림
        let hiding = Hiding::default();
        hiding.start();
        hiding.release();
        // when / then: 규칙 3 우선
        assert!(!should_show(hiding.is_hidden(), true));
        assert!(should_show(hiding.is_hidden(), false));
    }
}
