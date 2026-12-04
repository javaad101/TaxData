//
//  NotesInspectorView.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import SwiftUI
import TaxData

struct NotesInspectorView: View {
    @AppStorage("readerFontSize") private var readerFontSize: Double = 16.0

    let sectionID: String?
    let corpus: CorpusController
    var document: Binding<TaxWorkflowDocument>?
    let onStudyDataChanged: () -> Void
    let onClose: () -> Void

    @State private var summary: SectionSummary? = nil
    @State private var savedText: String = ""

    var body: some View {
        Group {
            if let sectionID, let summary {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(summary.displayTitle)
                            .font(.headline)
                        if !summary.heading.isEmpty {
                            Text(summary.heading)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)

                    Divider()

                    SectionNotesBoxView(
                        sectionID: sectionID,
                        savedText: savedText,
                        fontSize: readerFontSize,
                        expandsVertically: true,
                        onSave: { newText in
                            saveNote(newText, summary: summary)
                        },
                        onClose: onClose
                    )
                    .id(sectionID)
                    .padding(12)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            } else {
                ContentUnavailableView(
                    "No Section Selected",
                    systemImage: "note.text",
                    description: Text("Open a Code or Regulation section to take notes.")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task(id: sectionID) {
            loadSectionNote(for: sectionID)
        }
    }

    private func loadSectionNote(for id: String?) {
        guard let id else {
            summary = nil
            savedText = ""
            return
        }
        summary = corpus.database.summary(forID: id)
        let dbNote = corpus.database.userNote(for: id)
        if !dbNote.isEmpty {
            savedText = dbNote
        } else if let docNote = document?.wrappedValue.note(for: id) {
            savedText = String(docNote.characters)
        } else {
            savedText = ""
        }
    }

    private func saveNote(_ newText: String, summary: SectionSummary) {
        savedText = newText
        document?.wrappedValue.setNote(AttributedString(newText), for: summary.id)
        try? corpus.database.saveUserNote(newText, for: summary.id)
        onStudyDataChanged()

        Task {
            await SpotlightIndexer.indexUserNote(section: summary, noteText: newText)
        }
    }
}
