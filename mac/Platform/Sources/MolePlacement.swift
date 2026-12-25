import Foundation

/// 카드를 두더지 어느 쪽에 열지.
public enum CardSide: Equatable, Sendable {
    case left, right
}

/// 화면 한 대. 커서가 어느 화면인지는 [frame]으로 보고, 창은 메뉴 막대·Dock을 뺀 [workArea] 안에 둔다.
public struct DisplayArea: Equatable, Sendable {
    public let frame: CGRect
    public let workArea: CGRect

    public init(frame: CGRect, workArea: CGRect) {
        self.frame = frame
        self.workArea = workArea
    }
}

/// 두더지 창 자리 계산(Windows `placement.rs`·`card.rs`와 같은 값). 좌표는 AppKit 기준(왼쪽 아래가 원점).
/// [areas]는 화면마다의 작업 영역(`NSScreen.visibleFrame`)이고 첫 번째가 주 화면이다.
public enum MolePlacement {
    public static let edgeMargin: CGFloat = 24
    public static let snapDistance: CGFloat = 48
    /// 이만큼 안이면 창이 화면 왼쪽 가장자리에 붙은 것으로 본다(가장자리 여백 24보다 조금 넉넉히, Windows `LEFT_EDGE_SLACK`).
    public static let leftEdgeSlack: CGFloat = 32

    /// 저장한 자리의 창이 어느 화면과 겹치면 붙인 자리로, 없거나 모든 화면 밖이면 주 화면 오른쪽 아래로 둔다.
    public static func restore(saved: CGPoint?, size: CGSize, areas: [CGRect]) -> CGPoint {
        guard let saved, areas.contains(where: { overlapArea($0, CGRect(origin: saved, size: size)) > 0 }) else {
            return defaultOrigin(size: size, areas: areas)
        }
        return snap(saved, size: size, areas: areas)
    }

    /// 화면 안으로 당기고, 가장자리에서 [snapDistance]보다 가까우면 여백 [edgeMargin]으로 붙인다.
    public static func snap(_ origin: CGPoint, size: CGSize, areas: [CGRect]) -> CGPoint {
        guard let area = area(for: CGRect(origin: origin, size: size), in: areas) else { return origin }
        let bounds = innerBounds(of: area, size: size)
        return CGPoint(
            x: snapped(origin.x, low: bounds.minX, high: bounds.maxX),
            y: snapped(origin.y, low: bounds.minY, high: bounds.maxY)
        )
    }

    /// 카드는 두더지 왼쪽에 연다. 창이 화면 왼쪽 가장자리에 붙었을 때만 오른쪽이다(DSK-001, Windows `card.rs`).
    /// 창 자리만 보고 정해서, 지금 카드가 어느 쪽인지에 따라 답이 바뀌지 않는다.
    public static func cardSide(windowFrame: CGRect, areas: [CGRect]) -> CardSide {
        guard let area = area(for: windowFrame, in: areas) else { return .left }
        return windowFrame.minX - area.minX <= leftEdgeSlack ? .right : .left
    }

    /// 빠른 창 자리. 두더지가 보이면 두더지 위(DSK-003 규칙 2), 숨어 있으면([visibleMole]이 nil) 기본 자리(규칙 6)다.
    public static func quickOrigin(
        visibleMole: CGRect?, cursor: CGPoint, quickSize: CGSize, displays: [DisplayArea], gap: CGFloat
    ) -> CGPoint {
        guard let visibleMole else {
            return quickDefaultOrigin(cursor: cursor, quickSize: quickSize, displays: displays)
        }
        return quickOrigin(moleFrame: visibleMole, quickSize: quickSize, areas: displays.map(\.workArea), gap: gap)
    }

    /// 빠른 창을 두더지 바로 위, 오른쪽 끝을 맞춰 띄운다(DSK-003 규칙 2, Windows `place_quick_above_mole`).
    /// 작업 영역 밖으로 나가면 안으로 넣는다.
    public static func quickOrigin(moleFrame: CGRect, quickSize: CGSize, areas: [CGRect], gap: CGFloat) -> CGPoint {
        let wanted = CGPoint(x: moleFrame.maxX - quickSize.width, y: moleFrame.maxY + gap)
        let center = CGPoint(x: moleFrame.midX, y: moleFrame.midY)
        guard let area = areas.first(where: { $0.contains(center) }) ?? areas.first else { return wanted }
        let maxX = max(area.minX, area.maxX - quickSize.width)
        let maxY = max(area.minY, area.maxY - quickSize.height)
        return CGPoint(x: min(max(wanted.x, area.minX), maxX), y: min(max(wanted.y, area.minY), maxY))
    }

    /// 두더지를 숨긴 동안의 빠른 창 자리(DSK-003 규칙 6, Windows `place_quick_at_default`).
    /// 지금 커서가 있는 화면의 작업 영역 아래 가운데다. 커서가 있는 화면을 모르면 주 화면이다.
    public static func quickDefaultOrigin(cursor: CGPoint, quickSize: CGSize, displays: [DisplayArea]) -> CGPoint {
        // 화면 맨 위의 마우스 y는 화면 높이와 같아 `CGRect.contains`로는 빠진다.
        let display = displays.first { NSMouseInRect(cursor, $0.frame, false) } ?? displays.first
        guard let area = display?.workArea else { return .zero }
        return CGPoint(x: area.minX + max(0, (area.width - quickSize.width) / 2), y: area.minY)
    }

    /// 창이 놓인 화면. 창 중심이 든 화면, 없으면 가장 많이 겹친 화면, 그것도 없으면 주 화면이다.
    /// 맥 원점은 왼쪽 아래라 Dock 쪽(작업 영역 밖)에 놓여도 그 화면에 붙어야 한다.
    private static func area(for frame: CGRect, in areas: [CGRect]) -> CGRect? {
        let center = CGPoint(x: frame.midX, y: frame.midY)
        if let containing = areas.first(where: { $0.contains(center) }) { return containing }
        let largest = areas.max { overlapArea($0, frame) < overlapArea($1, frame) }
        if let largest, overlapArea(largest, frame) > 0 { return largest }
        return areas.first
    }

    private static func overlapArea(_ area: CGRect, _ frame: CGRect) -> CGFloat {
        let overlap = area.intersection(frame)
        return overlap.isNull ? 0 : overlap.width * overlap.height
    }

    private static func defaultOrigin(size: CGSize, areas: [CGRect]) -> CGPoint {
        guard let primary = areas.first else { return .zero }
        return CGPoint(x: primary.maxX - size.width - edgeMargin, y: primary.minY + edgeMargin)
    }

    /// 창 원점이 놓일 수 있는 범위. 창이 영역보다 크면 낮은 쪽에 맞춘다.
    private static func innerBounds(of area: CGRect, size: CGSize) -> (minX: CGFloat, maxX: CGFloat, minY: CGFloat, maxY: CGFloat) {
        let minX = area.minX + edgeMargin
        let minY = area.minY + edgeMargin
        let maxX = max(minX, area.maxX - size.width - edgeMargin)
        let maxY = max(minY, area.maxY - size.height - edgeMargin)
        return (minX, maxX, minY, maxY)
    }

    private static func snapped(_ value: CGFloat, low: CGFloat, high: CGFloat) -> CGFloat {
        let clamped = min(max(value, low), high)
        if clamped - low < snapDistance { return low }
        if high - clamped < snapDistance { return high }
        return clamped
    }
}
