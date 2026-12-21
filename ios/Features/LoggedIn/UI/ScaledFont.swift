import SwiftUI

/// 기기 글자 크기(Dynamic Type)를 따르는 고정폭 글꼴. 시안의 pt 값을 기본 크기로 두고 본문 비율로 키운다.
/// 보관함·설정·휴지통 화면에 쓴다. 터미널 탭은 고정폭 줄 맞춤 때문에 고정 크기다(U10-A-09).
struct ScaledFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight
    private let design: Font.Design

    init(size: CGFloat, weight: Font.Weight, design: Font.Design) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: .body)
        self.weight = weight
        self.design = design
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight, design: design))
    }
}

extension View {
    func scaledFont(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> some View {
        modifier(ScaledFont(size: size, weight: weight, design: design))
    }
}
