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
    let highlightedAnchor: String?
    let filterQueryLowercased: String
    let onOpenCitation: (CitationTarget, OpenDisposition) -> Void
    let onPopOutCitation: (CitationTarget) -> Void

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(blocks) { block in
                if filterQueryLowercased.isEmpty || block.plainTextLowercased.contains(filterQueryLowercased) {
                    ProvisionBlockRowView(
                        block: block,
                        fontSize: fontSize,
                        showGutter: showGutter,
                        isAnchorHighlighted: (highlightedAnchor != nil && block.anchorPath == highlightedAnchor),
                        onOpenCitation: onOpenCitation,
                        onPopOutCitation: onPopOutCitation
                    )
                    .id(block.id)
                }
            }
        }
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
