import CoreSpotlight
import SwiftUI
import TaxData

public struct WorkspaceView: View {
    @Environment(\.openWindow) private var openWindow
    @AppStorage(ViewVisibilityKey.showNotesInspector) private var showNotesInspector: Bool = false
    @Binding public var document: TaxWorkflowDocument
    @Bindable public var corpus: CorpusController

    @State private var windowUI = WindowUIState()
    @FocusState private var searchFieldFocused: Bool

    public init(document: Binding<TaxWorkflowDocument>, corpus: CorpusController) {
        self._document = document
        self.corpus = corpus
    }

    public var body: some View {
        NavigationSplitView {
            SidebarContainerView(
                document: $document,
                corpus: corpus,
                windowUI: windowUI,
                searchFieldFocused: $searchFieldFocused,
                onOpenRoute: { route, inNewTab in
                    openRoute(route, inNewTab: inNewTab)
                },
                onOpenNote: { sectionID in
                    showNotesInspector = true
                    openRoute(ProvisionRoute(sectionID: sectionID), inNewTab: false)
                },
                onOpenCitation: { target, disposition in
                    _ = openCitation(target, disposition: disposition)
                },
                onPopOutRoute: { route in
                    openWindow(value: route)
                }
            )
            .navigationSplitViewColumnWidth(min: 250, ideal: 300, max: 380)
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
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showNotesInspector.toggle()
                } label: {
                    Label("Notes Inspector", systemImage: "sidebar.right")
                }
                .help("Show/Hide Notes Inspector (⌥⌘N)")
            }
        }
        .sheet(isPresented: $corpus.isShowingVolumeManager) {
            VolumeManagerSheet(corpus: corpus)
        }
        .focusedSceneValue(\.focusedWindowActions, focusedActions)
        .onChange(of: windowUI.searchFocusRequestToken) { _, _ in
            windowUI.activeSidebarTab = .search
            searchFieldFocused = true
        }
        .onChange(of: windowUI.searchQuery) { _, _ in
            windowUI.updateSearch(using: corpus.database)
        }
        .onChange(of: windowUI.searchScope) { _, _ in
            windowUI.updateSearch(using: corpus.database)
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

            if let pending = NavigationBridge.shared.pendingRoute {
                NavigationBridge.shared.pendingRoute = nil
                openRoute(pending, inNewTab: false)
            } else if document.tabs.isEmpty {
                if let last = corpus.database.recentHistory(limit: 1).first {
                    openRoute(ProvisionRoute(sectionID: last.summary.id, anchor: last.anchor), inNewTab: false)
                } else if let sec1 = corpus.database.resolve(CitationTarget(corpus: .irc, sectionNumber: "1")) {
                    openRoute(ProvisionRoute(sectionID: sec1.id), inNewTab: false)
                }
            }
        }
    }

    // MARK: - Actions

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
            },
            goForward: {
                document.goForwardInActiveTab { corpus.title(forSectionID: $0) }
            },
            toggleNotes: {
                showNotesInspector.toggle()
            },
            togglePin: {
                guard let route = activeRoute else { return }
                document.togglePin(route)
                let db = corpus.database
                if let folderID = db.bookmarkFolders().first?.id {
                    _ = try? db.toggleBookmark(sectionID: route.sectionID, folderID: folderID, anchor: route.anchor)
                    windowUI.studyRefreshToken &+= 1
                }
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
            windowUI.activeSidebarTab = .search
            windowUI.searchQuery = target.sectionNumber
            searchFieldFocused = true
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
