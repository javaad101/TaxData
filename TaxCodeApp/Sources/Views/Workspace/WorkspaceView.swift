//
//  WorkspaceView.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import CoreSpotlight
import SwiftUI
import TaxData

public struct WorkspaceView: View {
    @Environment(\.openWindow) private var openWindow
    @Binding public var document: TaxWorkflowDocument
    @Bindable public var corpus: CorpusController

    @State private var windowUI = WindowUIState()
    @State private var newFolderName: String = ""
    @State private var folderBeingRenamed: BookmarkFolder? = nil
    @State private var renameFolderText: String = ""
    @State private var cachedAdjacent: (previous: SectionSummary?, next: SectionSummary?) = (nil, nil)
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
                folders: windowUI.userFolders,
                folderCounts: windowUI.folderSectionCounts,
                onCreateFolder: {
                    windowUI.isShowingNewFolderPrompt = true
                },
                onRenameFolder: { folder in
                    folderBeingRenamed = folder
                    renameFolderText = folder.name
                },
                onReorderFolders: { orderedIDs in
                    try? corpus.database.reorderBookmarkFolders(orderedIDs: orderedIDs)
                    windowUI.studyRefreshToken &+= 1
                },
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
                }
            )
            .toolbar {
                ToolbarItemGroup {
                    Button {
                        document.goBackInActiveTab { corpus.title(forSectionID: $0) }
                        windowUI.selectedSectionID = document.activeTab?.route.sectionID
                    } label: {
                        Label("Back", systemImage: "chevron.left")
                    }
                    .disabled(document.activeTab?.backStack.isEmpty ?? true)
                    .help("Back (⌘[)")

                    Button {
                        document.goForwardInActiveTab { corpus.title(forSectionID: $0) }
                        windowUI.selectedSectionID = document.activeTab?.route.sectionID
                    } label: {
                        Label("Forward", systemImage: "chevron.right")
                    }
                    .disabled(document.activeTab?.forwardStack.isEmpty ?? true)
                    .help("Forward (⌘])")
                }
            }
        }
        .searchable(text: $windowUI.searchQuery, prompt: "Search")
        .onSubmit(of: .search) {
            let query = windowUI.searchQuery
            windowUI.submittedSearchQuery = query
            Task { @MainActor in
                let completed = await windowUI.reloadListAsync(using: corpus.database, corpusTotalCount: corpus.totalSectionCount)
                guard completed else { return }
                if let first = windowUI.listItems.first {
                    windowUI.selectedSectionID = first.id
                    openRoute(ProvisionRoute(sectionID: first.summary.id, anchor: first.targetAnchor), inNewTab: false)
                    listFocused = true
                } else if let target = CitationResolver.parse(query) {
                    openCitation(target, disposition: .currentPane)
                }
            }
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
        .alert(
            "Rename Folder",
            isPresented: Binding(
                get: { folderBeingRenamed != nil },
                set: { if !$0 { folderBeingRenamed = nil; renameFolderText = "" } }
            )
        ) {
            TextField("Folder Name", text: $renameFolderText)
            Button("Cancel", role: .cancel) {
                folderBeingRenamed = nil
                renameFolderText = ""
            }
            Button("Rename") {
                if let folder = folderBeingRenamed {
                    try? corpus.database.renameBookmarkFolder(id: folder.id, to: renameFolderText)
                    windowUI.studyRefreshToken &+= 1
                }
                folderBeingRenamed = nil
                renameFolderText = ""
            }
        }
        .focusedSceneValue(\.focusedWindowActions, focusedActions)
        .onChange(of: windowUI.searchQuery) { _, newValue in
            if newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !windowUI.submittedSearchQuery.isEmpty {
                windowUI.submittedSearchQuery = ""
                windowUI.triggerReload(using: corpus.database, corpusTotalCount: corpus.totalSectionCount)
            }
        }
        .onChange(of: windowUI.sidebarSelection) { _, _ in
            windowUI.triggerReload(using: corpus.database, corpusTotalCount: corpus.totalSectionCount)
        }
        .onChange(of: windowUI.favoritesOnly) { _, _ in
            windowUI.triggerReload(using: corpus.database, corpusTotalCount: corpus.totalSectionCount)
        }
        .onChange(of: windowUI.studyRefreshToken) { _, _ in
            windowUI.refreshFolders(using: corpus.database)
            if windowUI.favoritesOnly || windowUI.sidebarSelection != .all {
                windowUI.triggerReload(using: corpus.database, corpusTotalCount: corpus.totalSectionCount)
            }
        }
        .onChange(of: windowUI.selectedSectionID) { _, newID in
            guard let newID else { return }
            if document.activeTab?.route.sectionID != newID {
                let item = windowUI.item(forID: newID)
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
        .task(id: document.activeTab?.route.sectionID) {
            guard let secID = document.activeTab?.route.sectionID else {
                cachedAdjacent = (nil, nil)
                return
            }
            let db = corpus.database
            let adj = await Task.detached(priority: .utility) {
                guard let summary = db.summary(forID: secID) else {
                    return (previous: Optional<SectionSummary>.none, next: Optional<SectionSummary>.none)
                }
                return db.adjacentSections(around: summary)
            }.value
            guard !Task.isCancelled else { return }
            cachedAdjacent = adj
        }
        .task {
            NavigationBridge.shared.onOpenRoute = { route in
                openRoute(route, inNewTab: false)
            }
            await corpus.bootstrapIfNeeded()
            windowUI.refreshFolders(using: corpus.database)
            await windowUI.reloadListAsync(using: corpus.database, corpusTotalCount: corpus.totalSectionCount)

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
        let adjacent = cachedAdjacent
        let isPinned = activeRoute.map { document.isPinned($0) || document.hasAnyPin(forSectionID: $0.sectionID) } ?? false

        return FocusedWindowActions(
            newFolder: { windowUI.isShowingNewFolderPrompt = true },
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
        let db = corpus.database
        Task.detached(priority: .utility) {
            db.recordHistoryVisit(sectionID: route.sectionID, anchor: route.anchor)
        }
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
            windowUI.searchQuery = target.sectionNumber
            windowUI.submittedSearchQuery = target.sectionNumber
            windowUI.triggerReload(using: corpus.database, corpusTotalCount: corpus.totalSectionCount)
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
