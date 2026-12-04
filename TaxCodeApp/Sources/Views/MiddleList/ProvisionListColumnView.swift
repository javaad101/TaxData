//
//  ProvisionListColumnView.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import SwiftUI
import TaxData

struct ProvisionListColumnView: View {
    @Bindable var windowUI: WindowUIState
    let corpus: CorpusController
    var listFocused: FocusState<Bool>.Binding

    let onOpenNewTab: (ProvisionRoute) -> Void
    let onOpenInSplitPane: (ProvisionRoute) -> Void
    let onPopOut: (ProvisionRoute) -> Void
    let onToggleFolderMembership: (String, String) -> Void

    var body: some View {
        let folders = windowUI.userFolders
        let scopeTitle = windowUI.scopeTitle(folders: folders)
        let count = windowUI.listItems.count
        let favSuffix = windowUI.favoritesOnly ? " · Flagged" : ""
        let subtitle: String = if windowUI.isSearching {
            "\(scopeTitle) — \(count) \(count == 1 ? "result" : "results")\(favSuffix)"
        } else {
            "\(count) \(count == 1 ? "section" : "sections")\(favSuffix)"
        }

        Group {
            if windowUI.listItems.isEmpty {
                if windowUI.isSearching {
                    ContentUnavailableView.search(text: windowUI.submittedSearchQuery)
                } else {
                    ContentUnavailableView(
                        windowUI.favoritesOnly ? "No Flagged Sections" : "No Sections",
                        systemImage: windowUI.favoritesOnly ? "flag" : "folder",
                        description: Text(windowUI.favoritesOnly
                            ? "Turn off the Flag filter or flag a section from the toolbar."
                            : "Add sections to this folder using the Folders menu in the toolbar.")
                    )
                }
            } else {
                List(windowUI.listItems, selection: $windowUI.selectedSectionID) { item in
                    ProvisionListRowView(item: item)
                        .tag(item.id)
                }
                .id(windowUI.listScopeID)
                .listStyle(.inset)
                .focused(listFocused)
                .contextMenu(forSelectionType: String.self) { selectedIDs in
                    if let sectionID = selectedIDs.first {
                        let item = windowUI.item(forID: sectionID)
                        let route = ProvisionRoute(sectionID: sectionID, anchor: item?.targetAnchor)
                        let memberFolderIDs = corpus.database.bookmarkedFolderIDs(for: sectionID)
                        Button("Open in New Tab") {
                            onOpenNewTab(route)
                        }
                        Button("Open in Split View") {
                            onOpenInSplitPane(route)
                        }
                        Button("Open in Separate Window") {
                            onPopOut(route)
                        }
                        Divider()
                        Button {
                            onToggleFolderMembership(sectionID, TaxDatabase.favoritesFolderID)
                        } label: {
                            Label(
                                memberFolderIDs.contains(TaxDatabase.favoritesFolderID) ? "Remove Flag" : "Flag",
                                systemImage: memberFolderIDs.contains(TaxDatabase.favoritesFolderID) ? "flag.slash" : "flag"
                            )
                        }
                        if !folders.isEmpty {
                            Menu("Folders") {
                                ForEach(folders) { folder in
                                    Button {
                                        onToggleFolderMembership(sectionID, folder.id)
                                    } label: {
                                        if memberFolderIDs.contains(folder.id) {
                                            Label(folder.name, systemImage: "checkmark")
                                        } else {
                                            Label(folder.name, systemImage: "folder")
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(windowUI.isSearching ? "Searching" : scopeTitle)
        .navigationSubtitle(subtitle)
        .toolbar {
            ToolbarItemGroup {
                Button {
                    windowUI.isShowingNewFolderPrompt = true
                } label: {
                    Label("New Folder", systemImage: "folder.badge.plus")
                }
                .help("Create a new folder")

                Button {
                    windowUI.favoritesOnly.toggle()
                } label: {
                    Label(
                        "Filter Flagged",
                        systemImage: windowUI.favoritesOnly
                            ? "line.3.horizontal.decrease.circle.fill"
                            : "line.3.horizontal.decrease"
                    )
                }
                .help(windowUI.favoritesOnly ? "Showing Flagged Only" : "Filter Flagged Sections")
            }
        }
    }
}
