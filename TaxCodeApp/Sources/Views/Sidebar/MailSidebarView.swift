//
//  MailSidebarView.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import SwiftUI
import TaxData

struct MailSidebarView: View {
    let corpus: CorpusController
    @Binding var selection: SidebarSelection
    let folders: [BookmarkFolder]
    let folderCounts: [String: Int]
    let onCreateFolder: () -> Void
    let onRenameFolder: (BookmarkFolder) -> Void
    let onReorderFolders: ([String]) -> Void
    let onDeleteFolder: (String) -> Void

    @State private var isHoveringFoldersHeader: Bool = false

    var body: some View {
        List(selection: Binding<SidebarSelection?>(
            get: { selection },
            set: { if let newValue = $0 { selection = newValue } }
        )) {
            HStack {
                Text("All")
                Spacer(minLength: 4)
                if corpus.totalSectionCount > 0 {
                    Text("\(corpus.totalSectionCount)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
            .tag(SidebarSelection.all)

            Section {
                ForEach(folders) { folder in
                    let count = folderCounts[folder.id] ?? 0
                    HStack {
                        Label(folder.name, systemImage: "folder")
                        Spacer(minLength: 4)
                        if count > 0 {
                            Text("\(count)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }
                    .tag(SidebarSelection.folder(folder.id))
                    .contextMenu {
                        Button("Rename Folder…") {
                            onRenameFolder(folder)
                        }
                        Divider()
                        Button("Delete Folder", role: .destructive) {
                            onDeleteFolder(folder.id)
                        }
                    }
                }
                .onMove { source, destination in
                    var orderedIDs = folders.map(\.id)
                    orderedIDs.move(fromOffsets: source, toOffset: destination)
                    onReorderFolders(orderedIDs)
                }
            } header: {
                HStack(spacing: 4) {
                    Text("Folders")
                    Spacer(minLength: 4)
                    if isHoveringFoldersHeader {
                        Button(action: onCreateFolder) {
                            Image(systemName: "plus")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("New Folder (⇧⌘N)")
                    }
                }
                .contentShape(Rectangle())
                .onHover { hovering in
                    isHoveringFoldersHeader = hovering
                }
            }
        }
        .listStyle(.sidebar)
    }
}
