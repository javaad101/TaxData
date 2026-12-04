//
//  SectionToolbarView.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import SwiftUI

struct SectionToolbarView: View {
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
        HStack(spacing: 5) {
            TextField("Filter…", text: $filterText)
                .textFieldStyle(.roundedBorder)
                .controlSize(.small)
                .frame(width: 130)

            HStack(spacing: 2) {
                Button {
                    readerFontSize = max(12, readerFontSize - 1.5)
                } label: {
                    Image(systemName: "textformat.size.smaller")
                }
                .help("Smaller Text (⌘-)")

                Button {
                    readerFontSize = min(30, readerFontSize + 1.5)
                } label: {
                    Image(systemName: "textformat.size.larger")
                }
                .help("Bigger Text (⌘+)")
            }

            Button(action: onPrevious) {
                Image(systemName: "chevron.up")
            }
            .disabled(!canGoPrevious)

            Button(action: onNext) {
                Image(systemName: "chevron.down")
            }
            .disabled(!canGoNext)

            if showPinControl {
                Button(action: onTogglePin) {
                    Image(systemName: isPinned ? "pin.fill" : "pin")
                }
                .help("Pin")
            }

            Button(action: onToggleNotes) {
                Image(systemName: hasSectionNote ? "note.text" : "square.and.pencil")
            }
            .help("Notes")

            if showSplitControl {
                Button(action: onSplit) {
                    Image(systemName: "rectangle.split.2x1")
                }
                .help("Split")
            }

            Button(action: onNewWindow) {
                Image(systemName: "arrow.up.right.square")
            }
            .help("New Window")
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
    }
}
