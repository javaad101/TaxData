//
//  HistoryAndStatutoryNotesView.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import SwiftUI
import TaxData

struct HistoryAndStatutoryNotesView: View {
    let notes: [DocumentNode]
    let fontSize: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("History & Statutory Notes (\(notes.count))")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            LazyVStack(alignment: .leading, spacing: 10) {
                ForEach(Array(notes.enumerated()), id: \.offset) { _, noteNode in
                    Text(noteNode.normalizedText)
                        .font(.system(size: max(12, fontSize - 2)))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.quaternary.opacity(0.25), in: RoundedRectangle(cornerRadius: 6))
                }
            }
        }
    }
}
