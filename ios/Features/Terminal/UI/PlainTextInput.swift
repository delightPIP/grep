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

extension View {
    /// 입력칸 테두리 안 여백까지 눌리게 한다. TextField는 글자 높이만큼만 눌려서
    /// 감싼 상자의 빈 곳을 눌러도 초점이 가지 않는다(U10-A-04).
    func focusesInputOnTap(_ focus: @escaping () -> Void) -> some View {
        contentShape(Rectangle()).onTapGesture(perform: focus)
    }
}
