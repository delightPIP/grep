//! 사용자가 숨긴 두더지(DSK-001 규칙 7 `1시간 숨기기`) 상태. 전체 화면 감시(규칙 3)와 다시 실행(규칙 13)이 함께 본다.
//! 숨길 때마다 번호를 새로 받는다. 숨김을 풀었다가 다시 숨기면 예전 타이머의 번호가 맞지 않아, 예전 타이머가 두더지를 일찍 띄우지 않는다.

use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};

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

/// 두더지를 보여야 하는지. 사용자가 숨겼거나 전체 화면 앱이 앞에 있으면 숨긴다(규칙 3·7, 규칙 13에서도 규칙 3이 우선).
pub fn should_show(user_hidden: bool, fullscreen: bool) -> bool {
    !user_hidden && !fullscreen
}

#[cfg(test)]
mod tests {
    use super::*;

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
