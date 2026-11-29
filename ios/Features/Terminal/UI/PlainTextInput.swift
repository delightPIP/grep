import SwiftUI

extension View {
    /// 명령·낱말 입력칸: 첫 글자를 대문자로 바꾸지 않고 자동 고침을 끈다. 맥(ADR-0021)에는 대문자 설정이 없다.
    func plainTextInput() -> some View {
        #if os(iOS)
        textInputAutocapitalization(.never).autocorrectionDisabled()
        #else
        autocorrectionDisabled()
        #endif
    }
}
