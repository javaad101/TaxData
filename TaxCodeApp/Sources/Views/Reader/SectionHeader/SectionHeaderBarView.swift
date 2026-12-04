//
//  SectionHeaderBarView.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import SwiftUI
import TaxData

struct SectionHeaderBarView: View {
    let summary: SectionSummary
    let fontSize: Double
    let showToolbar: Bool
    @Binding var filterText: String
    @Binding var readerFontSize: Double
    let canGoPrevious: Bool
    let canGoNext: Bool
    let isPinned: Bool
    let hasSectionNote: Bool
    let showPinControl: Bool
    let showSplitControl: Bool
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onTogglePin: () -> Void
    let onToggleNotes: () -> Void
    let onSplit: () -> Void
    let onNewWindow: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(summary.displayTitle)
                    .font(.system(size: fontSize + 3, weight: .bold))
                if !summary.heading.isEmpty {
                    Text(summary.heading)
                        .font(.system(size: max(13, fontSize - 1), weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            if showToolbar {
                SectionToolbarView(
                    filterText: $filterText,
                    readerFontSize: $readerFontSize,
                    canGoPrevious: canGoPrevious,
                    canGoNext: canGoNext,
                    isPinned: isPinned,
                    hasSectionNote: hasSectionNote,
                    showPinControl: showPinControl,
                    showSplitControl: showSplitControl,
                    onPrevious: onPrevious,
                    onNext: onNext,
                    onTogglePin: onTogglePin,
                    onToggleNotes: onToggleNotes,
                    onSplit: onSplit,
                    onNewWindow: onNewWindow
                )
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }
}
