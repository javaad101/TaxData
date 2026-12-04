import AppKit
import CoreSpotlight
import SwiftUI
import TaxData

public struct WorkspaceView: View {
    @Environment(\.openWindow) private var openWindow
    @AppStorage(ViewVisibilityKey.showNotesInspector) private var showNotesInspector: Bool = false
    @Binding public var document: TaxWorkflowDocument
    @Bindable public var corpus: CorpusController

    @State private var windowUI = WindowUIState()
    @State private var isSearchPresented: Bool = false
    @State private var newFolderName: String = ""
    @FocusState private var listFocused: Bool

    public init(document: Binding<TaxWorkflowDocument>, corpus: CorpusController) {
        self._document = document
        self.corpus = corpus
    }

    public var body: some View {
        NavigationSplitView {
            MailSidebarView(
                corpus: corpus,
                selection: $windowUI.sidebarSelection,
                refreshToken: windowUI.studyRefreshToken,
                onDeleteFolder: { folderID in
                    if windowUI.sidebarSelection == .folder(folderID) {
                        windowUI.sidebarSelection = .all
                    }
                    try? corpus.database.deleteBookmarkFolder(id: folderID)
                    windowUI.studyRefreshToken &+= 1
                }
            )
            .navigationSplitViewColumnWidth(min: 190, ideal: 220, max: 270)
        } content: {
            ProvisionListColumnView(
                windowUI: windowUI,
                corpus: corpus,
                listFocused: $listFocused,
                onOpenNewTab: { route in
                    openRoute(route, inNewTab: true)
                },
                onOpenInSplitPane: { route in
                    document.openInSplitPane(route)
                },
                onPopOut: { route in
                    openWindow(value: route)
                },
                onToggleFolderMembership: { sectionID, folderID in
                    _ = try? corpus.database.toggleBookmark(sectionID: sectionID, folderID: folderID)
                    windowUI.studyRefreshToken &+= 1
                }
            )
            .navigationSplitViewColumnWidth(min: 280, ideal: 340, max: 460)
        } detail: {
            ReaderWorkspaceView(
                document: $document,
                corpus: corpus,
                windowUI: windowUI,
                onOpenRoute: { route, inNewTab in
                    openRoute(route, inNewTab: inNewTab)
                },
                onOpenCitation: { target, disposition in
                    _ = openCitation(target, disposition: disposition)
                },
                onPopOutRoute: { route in
                    openWindow(value: route)
                },
                onToggleSplitPane: {
                    toggleSplitPane()
                },
                onToggleNotes: {
                    showNotesInspector.toggle()
                }
            )
            .toolbar {
                ToolbarItemGroup(placement: .navigation) {
                    BackForwardGlassPillView(
                        canGoBack: !(document.activeTab?.backStack.isEmpty ?? true),
                        canGoForward: !(document.activeTab?.forwardStack.isEmpty ?? true),
                        onGoBack: {
                            document.goBackInActiveTab { corpus.title(forSectionID: $0) }
                            windowUI.selectedSectionID = document.activeTab?.route.sectionID
                        },
                        onGoForward: {
                            document.goForwardInActiveTab { corpus.title(forSectionID: $0) }
                            windowUI.selectedSectionID = document.activeTab?.route.sectionID
                        }
                    )
                }

                ToolbarItemGroup(placement: .primaryAction) {
                    let folders = corpus.database.userFolders()
                    let activeSectionID = document.activeTab?.route.sectionID
                    let memberIDs = activeSectionID.map { corpus.database.bookmarkedFolderIDs(for: $0) } ?? []
                    let _ = windowUI.studyRefreshToken

                    Menu {
                        if let activeSectionID {
                            let isFav = memberIDs.contains(TaxDatabase.favoritesFolderID)
                            Button {
                                _ = try? corpus.database.toggleBookmark(
                                    sectionID: activeSectionID,
                                    folderID: TaxDatabase.favoritesFolderID,
                                    anchor: document.activeTab?.route.anchor
                                )
                                windowUI.studyRefreshToken &+= 1
                            } label: {
                                Label(isFav ? "Remove Favorite" : "Favorite", systemImage: isFav ? "star.slash" : "star")
                            }

                            if !folders.isEmpty {
                                Divider()
                                ForEach(folders) { folder in
                                    Button {
                                        _ = try? corpus.database.toggleBookmark(
                                            sectionID: activeSectionID,
                                            folderID: folder.id,
                                            anchor: document.activeTab?.route.anchor
                                        )
                                        windowUI.studyRefreshToken &+= 1
                                    } label: {
                                        if memberIDs.contains(folder.id) {
                                            Label(folder.name, systemImage: "checkmark")
                                        } else {
                                            Label(folder.name, systemImage: "folder")
                                        }
                                    }
                                }
                            }
                            Divider()
                        }
                        Button {
                            windowUI.isShowingNewFolderPrompt = true
                        } label: {
                            Label("New Folder…", systemImage: "folder.badge.plus")
                        }
                    } label: {
                        Label("Folders", systemImage: "folder")
                    }
                    .disabled(activeSectionID == nil)
                    .help("Assign section to folders")

                    Button {
                        showNotesInspector.toggle()
                    } label: {
                        Label("Notes Inspector", systemImage: "info.circle")
                    }
                    .help("Show/Hide Notes Inspector (⌥⌘N)")
                }
            }
        }
        .searchable(
            text: $windowUI.searchQuery,
            isPresented: $isSearchPresented,
            placement: .toolbar,
            prompt: "Search"
        )
        .onSubmit(of: .search) {
            if let first = windowUI.listItems.first {
                windowUI.selectedSectionID = first.id
                openRoute(ProvisionRoute(sectionID: first.summary.id, anchor: first.targetAnchor), inNewTab: false)
                listFocused = true
            } else if let target = CitationResolver.parse(windowUI.searchQuery) {
                openCitation(target, disposition: .currentPane)
            }
        }
        .inspector(isPresented: $showNotesInspector) {
            NotesInspectorView(
                sectionID: document.activeTab?.route.sectionID,
                corpus: corpus,
                document: $document,
                onStudyDataChanged: {
                    windowUI.studyRefreshToken &+= 1
                },
                onClose: {
                    showNotesInspector = false
                }
            )
            .inspectorColumnWidth(min: 260, ideal: 320, max: 440)
        }
        .sheet(isPresented: $corpus.isShowingVolumeManager) {
            VolumeManagerSheet(corpus: corpus)
        }
        .alert("New Folder", isPresented: $windowUI.isShowingNewFolderPrompt) {
            TextField("Folder Name", text: $newFolderName)
            Button("Cancel", role: .cancel) {
                newFolderName = ""
            }
            Button("Create") {
                createFolderAndSelect()
            }
        } message: {
            Text("Organize sections for a class, deal, or research topic.")
        }
        .focusedSceneValue(\.focusedWindowActions, focusedActions)
        .onChange(of: windowUI.searchFocusRequestToken) { _, _ in
            isSearchPresented = true
            DispatchQueue.main.async {
                if let item = NSApp.keyWindow?.toolbar?.items.compactMap({ $0 as? NSSearchToolbarItem }).first {
                    item.beginSearchInteraction()
                }
            }
        }
        .onChange(of: windowUI.searchQuery) { _, _ in
            windowUI.reloadList(using: corpus.database)
        }
        .onChange(of: windowUI.sidebarSelection) { _, _ in
            windowUI.reloadList(using: corpus.database)
        }
        .onChange(of: windowUI.favoritesOnly) { _, _ in
            windowUI.reloadList(using: corpus.database)
        }
        .onChange(of: windowUI.studyRefreshToken) { _, _ in
            windowUI.reloadList(using: corpus.database)
        }
        .onChange(of: windowUI.selectedSectionID) { _, newID in
            guard let newID else { return }
            if document.activeTab?.route.sectionID != newID {
                let item = windowUI.listItems.first(where: { $0.id == newID })
                openRoute(ProvisionRoute(sectionID: newID, anchor: item?.targetAnchor), inNewTab: false)
            }
        }
        .onOpenURL { url in
            guard url.scheme == "taxlaw" else { return }
            let raw = url.absoluteString
                .replacingOccurrences(of: "taxlaw://cite/", with: "")
                .removingPercentEncoding ?? ""
            if let target = CitationResolver.parse(raw) {
                openCitation(target, disposition: .currentPane)
            }
        }
        .onContinueUserActivity(CSSearchableItemActionType) { activity in
            if let rawID = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String {
                handleSpotlightActivation(identifier: rawID)
            }
        }
        .task {
            NavigationBridge.shared.onOpenRoute = { route in
                openRoute(route, inNewTab: false)
            }
            await corpus.bootstrapIfNeeded()
            windowUI.reloadList(using: corpus.database)

            if let pending = NavigationBridge.shared.pendingRoute {
                NavigationBridge.shared.pendingRoute = nil
                openRoute(pending, inNewTab: false)
            }
        }
    }

    // MARK: - Actions

    private func createFolderAndSelect() {
        let trimmed = newFolderName.trimmingCharacters(in: .whitespacesAndNewlines)
        newFolderName = ""
        guard !trimmed.isEmpty else { return }
        if let created = try? corpus.database.createBookmarkFolder(name: trimmed) {
            if let activeID = document.activeTab?.route.sectionID {
                _ = try? corpus.database.toggleBookmark(
                    sectionID: activeID,
                    folderID: created.id,
                    anchor: document.activeTab?.route.anchor
                )
            }
            windowUI.studyRefreshToken &+= 1
        }
    }

    private var focusedActions: FocusedWindowActions {
        let activeRoute = document.activeTab?.route
        let activeSummary = activeRoute.flatMap { corpus.database.summary(forID: $0.sectionID) }
        let adjacent = activeSummary.map { corpus.database.adjacentSections(around: $0) } ?? (previous: nil, next: nil)
        let isPinned = activeRoute.map { document.isPinned($0) || document.hasAnyPin(forSectionID: $0.sectionID) } ?? false

        return FocusedWindowActions(
            focusSearch: { windowUI.requestSearchFocus() },
            newTab: {
                if let current = document.activeTab?.route {
                    openRoute(current, inNewTab: true)
                }
            },
            toggleSplitPane: { toggleSplitPane() },
            goBack: {
                document.goBackInActiveTab { corpus.title(forSectionID: $0) }
                windowUI.selectedSectionID = document.activeTab?.route.sectionID
            },
            goForward: {
                document.goForwardInActiveTab { corpus.title(forSectionID: $0) }
                windowUI.selectedSectionID = document.activeTab?.route.sectionID
            },
            toggleNotes: {
                showNotesInspector.toggle()
            },
            togglePin: {
                guard let route = activeRoute else { return }
                document.togglePin(route)
                _ = try? corpus.database.toggleBookmark(
                    sectionID: route.sectionID,
                    folderID: TaxDatabase.favoritesFolderID,
                    anchor: route.anchor
                )
                windowUI.studyRefreshToken &+= 1
            },
            previousSection: {
                if let prev = adjacent.previous {
                    openRoute(ProvisionRoute(sectionID: prev.id), inNewTab: false)
                }
            },
            nextSection: {
                if let next = adjacent.next {
                    openRoute(ProvisionRoute(sectionID: next.id), inNewTab: false)
                }
            },
            openInNewWindow: {
                if let route = activeRoute {
                    openWindow(value: route)
                }
            },
            canNewTab: activeRoute != nil,
            canGoBack: !(document.activeTab?.backStack.isEmpty ?? true),
            canGoForward: !(document.activeTab?.forwardStack.isEmpty ?? true),
            canToggleSectionActions: activeRoute != nil,
            isCurrentPinned: isPinned,
            canGoPreviousSection: adjacent.previous != nil,
            canGoNextSection: adjacent.next != nil
        )
    }

    private func handleSpotlightActivation(identifier: String) {
        if identifier.hasPrefix("note::") {
            let sectionID = String(identifier.dropFirst("note::".count))
            showNotesInspector = true
            openRoute(ProvisionRoute(sectionID: sectionID), inNewTab: false)
        } else {
            openRoute(ProvisionRoute(sectionID: identifier), inNewTab: false)
        }
    }

    public func openRoute(_ route: ProvisionRoute, inNewTab: Bool = false) {
        let title = corpus.title(forSectionID: route.sectionID)
        document.open(route, title: title, inNewTab: inNewTab)
        if windowUI.selectedSectionID != route.sectionID {
            windowUI.selectedSectionID = route.sectionID
        }
        corpus.database.recordHistoryVisit(sectionID: route.sectionID, anchor: route.anchor)
        windowUI.studyRefreshToken &+= 1
    }

    @discardableResult
    public func openCitation(_ target: CitationTarget, disposition: OpenDisposition = .currentPane) -> ProvisionRoute? {
        if let match = corpus.database.resolve(target) {
            let route = ProvisionRoute(sectionID: match.id, anchor: target.subsectionAnchor)
            switch disposition {
            case .currentPane:
                openRoute(route, inNewTab: false)
            case .newTab:
                openRoute(route, inNewTab: true)
            case .splitPane:
                document.openInSplitPane(route)
            }
            return route
        } else {
            isSearchPresented = true
            windowUI.searchQuery = target.sectionNumber
            return nil
        }
    }

    public func toggleSplitPane() {
        if document.splitPane != nil {
            document.closeSplitPane()
        } else if let current = document.activeTab?.route {
            let companion = corpus.defaultCompanionRoute(for: current)
            document.openInSplitPane(companion)
        }
    }
}
