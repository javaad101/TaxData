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
        let folders = corpus.database.userFolders()
        let scopeTitle = windowUI.scopeTitle(folders: folders)
        let count = windowUI.listItems.count
        let favSuffix = windowUI.favoritesOnly ? " · Favorites" : ""
        let subtitle: String = if windowUI.isSearching {
            "\(scopeTitle) — \(count) \(count == 1 ? "result" : "results")\(favSuffix)"
        } else {
            "\(count) \(count == 1 ? "section" : "sections")\(favSuffix)"
        }

        Group {
            if windowUI.listItems.isEmpty {
                if windowUI.isSearching {
                    ContentUnavailableView.search(text: windowUI.searchQuery)
                } else {
                    ContentUnavailableView(
                        windowUI.favoritesOnly ? "No Favorite Sections" : "No Sections",
                        systemImage: windowUI.favoritesOnly ? "star" : "folder",
                        description: Text(windowUI.favoritesOnly
                            ? "Turn off the Favorites filter or star a section from the Folders menu."
                            : "Add sections to this folder using the Folders menu in the toolbar.")
                    )
                }
            } else {
                List(windowUI.listItems, selection: $windowUI.selectedSectionID) { item in
                    let route = ProvisionRoute(sectionID: item.summary.id, anchor: item.targetAnchor)
                    ProvisionListRowView(item: item)
                        .tag(item.id)
                        .contextMenu {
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
                            let memberFolderIDs = corpus.database.bookmarkedFolderIDs(for: item.summary.id)
                            Button {
                                onToggleFolderMembership(item.summary.id, TaxDatabase.favoritesFolderID)
                            } label: {
                                Label(
                                    memberFolderIDs.contains(TaxDatabase.favoritesFolderID) ? "Remove Favorite" : "Add to Favorites",
                                    systemImage: memberFolderIDs.contains(TaxDatabase.favoritesFolderID) ? "star.slash" : "star"
                                )
                            }
                            if !folders.isEmpty {
                                Menu("Folders") {
                                    ForEach(folders) { folder in
                                        Button {
                                            onToggleFolderMembership(item.summary.id, folder.id)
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
                .listStyle(.inset)
                .focused(listFocused)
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
                        "Filter Favorites",
                        systemImage: windowUI.favoritesOnly
                            ? "line.3.horizontal.decrease.circle.fill"
                            : "line.3.horizontal.decrease"
                    )
                }
                .help(windowUI.favoritesOnly ? "Showing Favorites Only" : "Filter to Starred Provisions")
            }
        }
    }
}
