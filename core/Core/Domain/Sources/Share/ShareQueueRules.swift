/// 다른 앱에서 공유한 것을 대기열에서 올릴 때의 규칙(MOB-003 규칙 3·6, #336).
/// 대기열을 어디에 두고 언제 올리는지는 플랫폼이 정한다(iOS 앱 그룹·앱 실행, Android WorkManager).
/// iOS 공유 확장도 싣도록 플랫폼·RIBs를 모르는 순수 규칙만 둔다.
public enum ShareQueueRules {
    /// MOB-003 값: 다시 시도 상한. 이만큼 시도해도 못 올리면 끝내 실패(규칙 6)다.
    public static let maxAttempts = 5

    /// 다시 올리면 될 수 있는 실패인지. 망 문제와 서버 오류는 다시 올리고(규칙 3), 형식·크기 거절은 다시 올려도 같다.
    public static func isRetryable(_ failure: SaveFailure) -> Bool {
        switch failure {
        case .disconnected, .timedOut, .serverError: true
        case .unsupportedFormat, .tooLarge, .textTooLarge, .unreadable: false
        }
    }

    /// 앞서 [previousFailures]번 실패한 칸의 이번 시도가 마지막인지. 마지막 시도도 실패하면 끝내 실패로 뺀다.
    public static func isLastAttempt(previousFailures: Int) -> Bool {
        previousFailures + 1 >= maxAttempts
    }
}
