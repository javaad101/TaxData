//
//  ScopeHighlightBackground.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import SwiftUI

enum ScopeHighlightPalette {
    struct Tone {
        let fill: Color
        let border: Color
        let rail: Color
    }

    static func tone(for colorScheme: ColorScheme) -> Tone {
        if colorScheme == .dark {
            return Tone(
                fill: Color(red: 0.13, green: 0.17, blue: 0.23),
                border: Color(red: 0.24, green: 0.36, blue: 0.52),
                rail: Color(red: 0.38, green: 0.58, blue: 0.86)
            )
        } else {
            return Tone(
                fill: Color(red: 0.935, green: 0.965, blue: 1.0),
                border: Color(red: 0.76, green: 0.86, blue: 0.97),
                rail: Color(red: 0.42, green: 0.64, blue: 0.90)
            )
        }
    }
}

/// Renders a single very-light-blue hover highlight box across the hovered statutory/regulatory scope block.
struct NestedScopeBackgroundView: View {
    @Environment(\.colorScheme) private var colorScheme

    let scopeChain: [ScopeFrame]
    let openedDepths: Set<Int>
    let closedDepths: Set<Int>
    let activeHoveredDepth: Int?
    let isRootRowHovered: Bool
    let isAnchorHighlighted: Bool

    private static let indentStep: CGFloat = 28
    private static let rightStep: CGFloat = 8
    private static let cornerRadius: CGFloat = 6
    private static let edgeGap: CGFloat = 2.5
    private static let nestedGap: CGFloat = 3.5

    static func contentPadding(for block: RenderedProvisionBlock, enabled: Bool) -> EdgeInsets {
        guard enabled else {
            return EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0)
        }
        let maxDepth = min(block.scopeChain.last?.depth ?? 0, 7)
        guard maxDepth > 0 else {
            return EdgeInsets(top: 6, leading: 6, bottom: 6, trailing: 10)
        }
        let leading = CGFloat(maxDepth - 1) * indentStep + 14
        let trailing = CGFloat(maxDepth - 1) * rightStep + 12
        let topExtra = CGFloat(block.openedScopeDepths.count) * nestedGap + (block.openedScopeDepths.isEmpty ? 0 : 1.5)
        let bottomExtra = CGFloat(block.closedScopeDepths.count) * nestedGap + (block.closedScopeDepths.isEmpty ? 0 : 1.5)
        return EdgeInsets(
            top: 5 + topExtra,
            leading: leading,
            bottom: 5 + bottomExtra,
            trailing: trailing
        )
    }

    var body: some View {
        let maxDepth = min(scopeChain.last?.depth ?? 0, 7)
        if maxDepth > 0 {
            let clampedHoverDepth = activeHoveredDepth.flatMap { ($0 >= 1 && $0 <= maxDepth) ? $0 : nil }
            if clampedHoverDepth != nil || isAnchorHighlighted {
                Canvas { context, size in
                    guard size.width > 4, size.height > 2 else { return }

                    if let depth = clampedHoverDepth {
                        drawSingleScopeBox(
                            depth: depth,
                            context: &context,
                            size: size,
                            isTopOpen: openedDepths.contains(depth),
                            isBottomClosed: closedDepths.contains(depth)
                        )
                    } else if isAnchorHighlighted {
                        drawAnchorWash(depth: maxDepth, context: &context, size: size)
                    }
                }
                .allowsHitTesting(false)
            }
        } else if isRootRowHovered {
            Canvas { context, size in
                guard size.width > 4, size.height > 2 else { return }
                drawSingleScopeBox(
                    depth: 1,
                    context: &context,
                    size: size,
                    isTopOpen: true,
                    isBottomClosed: true
                )
            }
            .allowsHitTesting(false)
        } else if isAnchorHighlighted {
            Color.accentColor.opacity(0.10)
                .allowsHitTesting(false)
        }
    }

    private func drawSingleScopeBox(
        depth: Int,
        context: inout GraphicsContext,
        size: CGSize,
        isTopOpen: Bool,
        isBottomClosed: Bool
    ) {
        let left = CGFloat(depth - 1) * Self.indentStep + 0.5
        let right = size.width - CGFloat(depth - 1) * Self.rightStep - 0.5
        guard right > left + 4 else { return }

        let top = isTopOpen ? Self.edgeGap : 0
        let bottom = isBottomClosed ? (size.height - Self.edgeGap) : size.height
        guard bottom > top + 2 else { return }

        let halfW = (right - left) / 2
        let halfH = (bottom - top) / 2
        let topR = isTopOpen ? min(Self.cornerRadius, halfW, halfH) : 0
        let botR = isBottomClosed ? min(Self.cornerRadius, halfW, halfH) : 0

        let fillPath = roundedScopePath(
            left: left,
            right: right,
            top: top,
            bottom: bottom,
            topRadius: topR,
            bottomRadius: botR
        )

        let tone = ScopeHighlightPalette.tone(for: colorScheme)
        context.fill(fillPath, with: .color(tone.fill))

        if isAnchorHighlighted {
            context.fill(fillPath, with: .color(Color.accentColor.opacity(0.13)))
        }

        var borderPath = Path()
        borderPath.move(to: CGPoint(x: left, y: top + topR))
        borderPath.addLine(to: CGPoint(x: left, y: bottom - botR))
        borderPath.move(to: CGPoint(x: right, y: top + topR))
        borderPath.addLine(to: CGPoint(x: right, y: bottom - botR))

        if isTopOpen {
            borderPath.move(to: CGPoint(x: left, y: top + topR))
            if topR > 0 {
                borderPath.addArc(
                    center: CGPoint(x: left + topR, y: top + topR),
                    radius: topR,
                    startAngle: .degrees(180),
                    endAngle: .degrees(270),
                    clockwise: false
                )
            }
            borderPath.addLine(to: CGPoint(x: right - topR, y: top))
            if topR > 0 {
                borderPath.addArc(
                    center: CGPoint(x: right - topR, y: top + topR),
                    radius: topR,
                    startAngle: .degrees(270),
                    endAngle: .degrees(0),
                    clockwise: false
                )
            }
        }

        if isBottomClosed {
            borderPath.move(to: CGPoint(x: right, y: bottom - botR))
            if botR > 0 {
                borderPath.addArc(
                    center: CGPoint(x: right - botR, y: bottom - botR),
                    radius: botR,
                    startAngle: .degrees(0),
                    endAngle: .degrees(90),
                    clockwise: false
                )
            }
            borderPath.addLine(to: CGPoint(x: left + botR, y: bottom))
            if botR > 0 {
                borderPath.addArc(
                    center: CGPoint(x: left + botR, y: bottom - botR),
                    radius: botR,
                    startAngle: .degrees(90),
                    endAngle: .degrees(180),
                    clockwise: false
                )
            }
        }

        context.stroke(borderPath, with: .color(tone.border), lineWidth: 1)

        var accentRail = Path()
        accentRail.move(to: CGPoint(x: left + 1.25, y: top + topR))
        accentRail.addLine(to: CGPoint(x: left + 1.25, y: bottom - botR))
        let railColor = isAnchorHighlighted ? Color.accentColor : tone.rail.opacity(0.65)
        context.stroke(accentRail, with: .color(railColor), lineWidth: 2)
    }

    private func drawAnchorWash(depth: Int, context: inout GraphicsContext, size: CGSize) {
        let left = CGFloat(depth - 1) * Self.indentStep + 0.5
        let right = size.width - CGFloat(depth - 1) * Self.rightStep - 0.5
        guard right > left + 4 else { return }
        let isTopOpen = openedDepths.contains(depth)
        let isBottomClosed = closedDepths.contains(depth)
        let top = isTopOpen ? Self.edgeGap : 0
        let bottom = isBottomClosed ? (size.height - Self.edgeGap) : size.height
        guard bottom > top + 2 else { return }
        let halfW = (right - left) / 2
        let halfH = (bottom - top) / 2
        let topR = isTopOpen ? min(Self.cornerRadius, halfW, halfH) : 0
        let botR = isBottomClosed ? min(Self.cornerRadius, halfW, halfH) : 0
        let fillPath = roundedScopePath(
            left: left,
            right: right,
            top: top,
            bottom: bottom,
            topRadius: topR,
            bottomRadius: botR
        )
        context.fill(fillPath, with: .color(Color.accentColor.opacity(0.10)))
    }

    private func roundedScopePath(
        left: CGFloat,
        right: CGFloat,
        top: CGFloat,
        bottom: CGFloat,
        topRadius: CGFloat,
        bottomRadius: CGFloat
    ) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: left + topRadius, y: top))
        p.addLine(to: CGPoint(x: right - topRadius, y: top))
        if topRadius > 0 {
            p.addArc(
                center: CGPoint(x: right - topRadius, y: top + topRadius),
                radius: topRadius,
                startAngle: .degrees(270),
                endAngle: .degrees(0),
                clockwise: false
            )
        }
        p.addLine(to: CGPoint(x: right, y: bottom - bottomRadius))
        if bottomRadius > 0 {
            p.addArc(
                center: CGPoint(x: right - bottomRadius, y: bottom - bottomRadius),
                radius: bottomRadius,
                startAngle: .degrees(0),
                endAngle: .degrees(90),
                clockwise: false
            )
        }
        p.addLine(to: CGPoint(x: left + bottomRadius, y: bottom))
        if bottomRadius > 0 {
            p.addArc(
                center: CGPoint(x: left + bottomRadius, y: bottom - bottomRadius),
                radius: bottomRadius,
                startAngle: .degrees(90),
                endAngle: .degrees(180),
                clockwise: false
            )
        }
        p.addLine(to: CGPoint(x: left, y: top + topRadius))
        if topRadius > 0 {
            p.addArc(
                center: CGPoint(x: left + topRadius, y: top + topRadius),
                radius: topRadius,
                startAngle: .degrees(180),
                endAngle: .degrees(270),
                clockwise: false
            )
        }
        p.closeSubpath()
        return p
    }
}
