//
//  ReaderTabPillView.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import SwiftUI

struct ReaderTabPillView: View {
    let tab: ReaderTab
    let isSelected: Bool
    let onSelect: () -> Void
    let onClose: () -> Void
    let onPopOut: () -> Void
    let onOpenInSplitPane: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            Button(action: onSelect) {
                Text(tab.title)
                    .font(.caption.weight(isSelected ? .semibold : .regular))
                    .lineLimit(1)
            }
            .buttonStyle(.plain)

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            isSelected ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.10),
            in: RoundedRectangle(cornerRadius: 6)
        )
        .contextMenu {
            Button("Open in Separate Window", action: onPopOut)
            Button("Open in Split View", action: onOpenInSplitPane)
            Divider()
            Button("Close Tab", role: .destructive, action: onClose)
        }
    }
}
