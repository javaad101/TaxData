//
//  SectionNotesBoxView.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import SwiftUI

struct SectionNotesBoxView: View {
    let sectionID: String
    let savedText: String
    let fontSize: Double
    var expandsVertically: Bool = false
    let onSave: (String) -> Void
    let onClose: () -> Void

    @State private var draftText: String

    init(
        sectionID: String,
        savedText: String,
        fontSize: Double,
        expandsVertically: Bool = false,
        onSave: @escaping (String) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.sectionID = sectionID
        self.savedText = savedText
        self.fontSize = fontSize
        self.expandsVertically = expandsVertically
        self.onSave = onSave
        self.onClose = onClose
        self._draftText = State(initialValue: savedText)
    }

    private var isDirty: Bool {
        draftText != savedText
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text("Notes (Indexed in Spotlight)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                if isDirty {
                    Text("Unsaved")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.orange)
                } else if !savedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("Saved")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if isDirty {
                    Button("Save") {
                        onSave(draftText)
                    }
                    .controlSize(.small)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.return, modifiers: .command)
                } else {
                    Button("Save") {
                        onSave(draftText)
                    }
                    .controlSize(.small)
                    .buttonStyle(.bordered)
                    .disabled(true)
                    .keyboardShortcut(.return, modifiers: .command)
                }

                Button("Close", action: onClose)
                    .controlSize(.small)
                    .buttonStyle(.bordered)
            }

            TextEditor(text: $draftText)
                .font(.system(size: max(13, fontSize - 1)))
                .frame(minHeight: expandsVertically ? 160 : 72, maxHeight: expandsVertically ? .infinity : 160)
                .scrollContentBackground(.hidden)
                .padding(6)
                .background(.background, in: RoundedRectangle(cornerRadius: 6))
        }
        .padding(10)
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 8))
        .onChange(of: sectionID) { _, _ in
            draftText = savedText
        }
        .onChange(of: savedText) { _, newSaved in
            if draftText != newSaved {
                draftText = newSaved
            }
        }
    }
}
