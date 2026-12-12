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
    let showNestingHighlights: Bool
    let activeHoveredDepth: Int?
    let isRootRowHovered: Bool
    let isAnchorHighlighted: Bool
    let searchQuery: String
    let activeMatch: InSectionSearchMatch?
    let onSelectBlock: (RenderedProvisionBlock) -> Void
    let onHoverBlock: (RenderedProvisionBlock, Bool) -> Void
    let onFindInSection: () -> Void
    let onTextViewFocusChange: (Bool) -> Void
    let onOpenCitation: (CitationTarget, OpenDisposition) -> Void
    let onPopOutCitation: (CitationTarget) -> Void

    private var activeHeadingMatchOccurrence: Int? {
        guard let activeMatch,
              activeMatch.blockID == block.id,
              case .heading(let occ) = activeMatch.location else {
            return nil
        }
        return occ
    }

    private var activeBodyMatchOccurrence: Int? {
        guard let activeMatch,
              activeMatch.blockID == block.id,
              case .body(let occ) = activeMatch.location else {
            return nil
        }
        return occ
    }

    private var isTableMatchActive: Bool {
        guard let activeMatch,
              activeMatch.blockID == block.id,
              case .table = activeMatch.location else {
            return false
        }
        return true
    }

    var body: some View {
        let inlineLabel = (!showGutter ? block.gutterLabel : nil)
        let trimmedQuery = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let scopePadding = NestedScopeBackgroundView.contentPadding(for: block, enabled: showNestingHighlights)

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
                .padding(.top, (block.heading != nil ? 9 : 11) + (showNestingHighlights ? max(0, scopePadding.top - 5) : 0))
                .frame(width: ProvisionBodySheetView.gutterWidth, alignment: .trailing)

                Spacer().frame(width: 1)
            }

            VStack(alignment: .leading, spacing: 4) {
                if let heading = block.heading {
                    headingTextView(heading: heading, inlineLabel: inlineLabel, query: trimmedQuery)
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
                        searchQuery: trimmedQuery,
                        activeMatchOccurrence: activeBodyMatchOccurrence,
                        onOpenCitation: onOpenCitation,
                        onPopOutCitation: onPopOutCitation,
                        onFindInSection: onFindInSection,
                        onFocusChange: onTextViewFocusChange,
                        onHoverChange: { hovering in
                            onHoverBlock(block, hovering)
                        }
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
                    let hasTableMatch = !trimmedQuery.isEmpty && block.plainTextLowercased.contains(trimmedQuery.lowercased())
                    StatutoryTableView(tableNode: node)
                        .padding(.leading, 5)
                        .padding(.vertical, 4)
                        .background(
                            isTableMatchActive
                                ? Color.orange.opacity(0.18)
                                : (hasTableMatch ? Color.yellow.opacity(0.12) : Color.clear),
                            in: RoundedRectangle(cornerRadius: 6)
                        )
                }
            }
            .padding(scopePadding)
            .frame(maxWidth: 940, alignment: .leading)
            .background {
                if showNestingHighlights {
                    NestedScopeBackgroundView(
                        scopeChain: block.scopeChain,
                        openedDepths: block.openedScopeDepths,
                        closedDepths: block.closedScopeDepths,
                        activeHoveredDepth: activeHoveredDepth,
                        isRootRowHovered: isRootRowHovered,
                        isAnchorHighlighted: isAnchorHighlighted
                    )
                }
            }
            .padding(.leading, showGutter ? 14 : 14)
            .padding(.trailing, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(!showNestingHighlights && isAnchorHighlighted ? Color.accentColor.opacity(0.10) : Color.clear)
        .contentShape(Rectangle())
        .onHover { hovering in
            onHoverBlock(block, hovering)
        }
        .simultaneousGesture(
            TapGesture().onEnded {
                onSelectBlock(block)
            }
        )
    }

    @ViewBuilder
    private func headingTextView(heading: String, inlineLabel: String?, query: String) -> some View {
        let fullText = inlineLabel.map { "\($0) \(heading)" } ?? heading
        if query.isEmpty {
            if let inlineLabel {
                Text("\(inlineLabel) ")
                    .foregroundStyle(.secondary)
                + Text(heading)
                    .foregroundStyle(.primary)
            } else {
                Text(heading)
                    .foregroundStyle(.primary)
            }
        } else {
            Text(highlightedHeading(fullText: fullText, inlineLabel: inlineLabel, query: query))
        }
    }

    private func highlightedHeading(fullText: String, inlineLabel: String?, query: String) -> AttributedString {
        var attr = AttributedString(fullText)
        if let inlineLabel {
            let prefixLen = inlineLabel.count + 1
            let splitIndex = fullText.index(fullText.startIndex, offsetBy: min(prefixLen, fullText.count))
            if let attrSplit = AttributedString.Index(splitIndex, within: attr) {
                attr[attr.startIndex..<attrSplit].foregroundColor = .secondary
                attr[attrSplit..<attr.endIndex].foregroundColor = .primary
            }
        } else {
            attr.foregroundColor = .primary
        }

        let ranges = InSectionSearchEngine.matchRanges(of: query, in: fullText)
        for (idx, nsRange) in ranges.enumerated() {
            guard let strRange = Range(nsRange, in: fullText),
                  let start = AttributedString.Index(strRange.lowerBound, within: attr),
                  let end = AttributedString.Index(strRange.upperBound, within: attr) else {
                continue
            }
            attr[start..<end].backgroundColor = (activeHeadingMatchOccurrence == idx)
                ? Color.orange.opacity(0.62)
                : Color.yellow.opacity(0.38)
        }
        return attr
    }
}
