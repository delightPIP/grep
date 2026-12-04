import GrepCore

// JS 포트(`web/auth/auth-service.ts`, `support/browser-clipboard.ts`, `support/browser-file-port.ts`)가 돌려주는 문자열 값.
// shortcut: 포트는 아직 JS 객체로 받는다(ADR-0023 결정 5). 포트를 앱 채널로 옮기면 이 파일을 지운다.

extension SignInFailureReason {
    init?(bridgeName: String) {
        switch bridgeName {
        case "disconnected": self = .disconnected
        case "timedOut": self = .timedOut
        case "denied": self = .denied
        default: return nil
        }
    }
}

extension ClipboardResult {
    init?(bridgeName: String) {
        switch bridgeName {
        case "copied": self = .copied
        case "denied": self = .denied
        default: return nil
        }
    }
}

extension FileUploadError {
    init?(bridgeName: String) {
        switch bridgeName {
        case "cancelled": self = .cancelled
        case "unreachable": self = .unreachable
        case "timedOut": self = .timedOut
        case "rejected": self = .rejected
        case "missingFile": self = .missingFile
        default: return nil
        }
    }
}
