//
//  ProvisionBlockRowView.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import SwiftUI
import TaxData

struct ProvisionBlockRowView: View {
    let block: RenderedProvisionBlock
    let fontSize: Double
    let showGutter: Bool
    let isAnchorHighlighted: Bool
    let onOpenCitation: (CitationTarget, OpenDisposition) -> Void
    let onPopOutCitation: (CitationTarget) -> Void

    var body: some View {
        let inlineLabel = (!showGutter ? block.gutterLabel : nil)

        HStack(alignment: .top, spacing: 0) {
            if showGutter {
                HStack(spacing: 0) {
                    Spacer(minLength: 4)
                    if let label = block.gutterLabel {
                        Text(label)
                            .font(.system(size: max(11, fontSize - 3), weight: .regular, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .padding(.trailing, 10)
                .padding(.top, block.heading != nil ? 9 : 11)
                .frame(width: ProvisionBodySheetView.gutterWidth, alignment: .trailing)

                Spacer().frame(width: 1)
            }

            VStack(alignment: .leading, spacing: 4) {
                if let heading = block.heading {
                    Group {
                        if let inlineLabel {
                            Text("\(inlineLabel) ")
                                .foregroundStyle(.secondary)
                            + Text(heading)
                                .foregroundStyle(.primary)
                        } else {
                            Text(heading)
                                .foregroundStyle(.primary)
                        }
                    }
                    .font(.system(size: fontSize + 1, weight: .semibold))
                    .textSelection(.enabled)
                    .padding(.leading, 5)
                    .padding(.top, 4)
                }

                switch block.content {
                case .none:
                    if block.heading == nil, let inlineLabel {
                        Text(inlineLabel)
                            .font(.system(size: fontSize, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                            .padding(.leading, 5)
                            .padding(.top, 4)
                    }

                case .textBlock(let defaultAttributed, let citations, let isExtract):
                    let effectiveText: AttributedString = {
                        guard block.heading == nil, let inlineLabel else {
                            return defaultAttributed
                        }
                        var prefix = AttributedString("\(inlineLabel) ")
                        prefix.inlinePresentationIntent = .stronglyEmphasized
                        prefix.append(defaultAttributed)
                        return prefix
                    }()

                    SelectableStatutoryTextView(
                        attributedText: effectiveText,
                        fontSize: fontSize,
                        citations: citations,
                        onOpenCitation: onOpenCitation,
                        onPopOutCitation: onPopOutCitation
                    )
                    .padding(isExtract ? 8 : 0)
                    .padding(.leading, isExtract ? 0 : 5)
                    .background(
                        isExtract ? Color.secondary.opacity(0.07) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 6)
                    )

                case .table(let node):
                    if block.heading == nil, let inlineLabel {
                        Text(inlineLabel)
                            .font(.system(size: fontSize, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(.leading, 5)
                    }
                    StatutoryTableView(tableNode: node)
                        .padding(.leading, 5)
                        .padding(.vertical, 4)
                }
            }
            .padding(.leading, showGutter ? 14 : 11)
            .padding(.trailing, 20)
            .padding(.vertical, 6)
            .frame(maxWidth: 920, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(isAnchorHighlighted ? Color.accentColor.opacity(0.10) : Color.clear)
    }
}
