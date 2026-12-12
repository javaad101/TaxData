//
//  ProvisionBodySheetView.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import SwiftUI
import TaxData

struct ProvisionBodySheetView: View {
    static let gutterWidth: CGFloat = 68

    let blocks: [RenderedProvisionBlock]
    let fontSize: Double
    let showGutter: Bool
    let showNestingHighlights: Bool
    let hoveredAnchorPath: String?
    let hoveredRootBlockID: String?
    let highlightedAnchor: String?
    let searchQuery: String
    let activeMatch: InSectionSearchMatch?
    let onSelectBlock: (RenderedProvisionBlock) -> Void
    let onHoverBlock: (RenderedProvisionBlock, Bool) -> Void
    let onFindInSection: () -> Void
    let onTextViewFocusChange: (Bool) -> Void
    let onOpenCitation: (CitationTarget, OpenDisposition) -> Void
    let onPopOutCitation: (CitationTarget) -> Void

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(blocks) { block in
                let activeHoveredDepth: Int? = (showNestingHighlights && hoveredAnchorPath != nil)
                    ? block.scopeChain.first(where: { $0.anchorPath == hoveredAnchorPath })?.depth
                    : nil
                let isRootRowHovered = showNestingHighlights && block.scopeChain.isEmpty && hoveredRootBlockID == block.id
                ProvisionBlockRowView(
                    block: block,
                    fontSize: fontSize,
                    showGutter: showGutter,
                    showNestingHighlights: showNestingHighlights,
                    activeHoveredDepth: activeHoveredDepth,
                    isRootRowHovered: isRootRowHovered,
                    isAnchorHighlighted: (highlightedAnchor != nil && block.anchorPath == highlightedAnchor),
                    searchQuery: searchQuery,
                    activeMatch: (activeMatch?.blockID == block.id) ? activeMatch : nil,
                    onSelectBlock: onSelectBlock,
                    onHoverBlock: onHoverBlock,
                    onFindInSection: onFindInSection,
                    onTextViewFocusChange: onTextViewFocusChange,
                    onOpenCitation: onOpenCitation,
                    onPopOutCitation: onPopOutCitation
                )
                .id(block.id)
            }
        }
        .scrollTargetLayout()
        .background(alignment: .leading) {
            if showGutter {
                HStack(spacing: 0) {
                    Rectangle()
                        .fill(Color.primary.opacity(0.03))
                        .frame(width: Self.gutterWidth)
                    Rectangle()
                        .fill(Color.primary.opacity(0.12))
                        .frame(width: 1)
                }
            }
        }
    }
}
