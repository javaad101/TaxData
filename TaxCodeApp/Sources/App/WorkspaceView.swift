import CoreSpotlight
import SwiftUI
import TaxData

public struct WorkspaceView: View {
    @Environment(\.openWindow) private var openWindow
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
            sidebarView
                .navigationSplitViewColumnWidth(min: 250, ideal: 300, max: 380)
        } detail: {
            detailContent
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
        FocusedWindowActions(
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
            canNewTab: document.activeTab != nil,
            canGoBack: !(document.activeTab?.backStack.isEmpty ?? true),
            canGoForward: !(document.activeTab?.forwardStack.isEmpty ?? true)
        )
    }

    private func handleSpotlightActivation(identifier: String) {
        if identifier.hasPrefix("note::") {
            let sectionID = String(identifier.dropFirst("note::".count))
            windowUI.openNoteSectionID = sectionID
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

    // MARK: - 4-Tab Sidebar with Top Pinning + Spacer

    private var sidebarView: some View {
        VStack(spacing: 0) {
            Picker("", selection: $windowUI.activeSidebarTab) {
                ForEach(SidebarTab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 8)

            if let banner = corpus.statusBanner {
                HStack(spacing: 8) {
                    Text(banner)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                    Spacer(minLength: 4)
                    Button {
                        corpus.statusBanner = nil
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 6)
            }

            Group {
                switch windowUI.activeSidebarTab {
                case .search:
                    searchSidebarTab
                case .browse:
                    browseSidebarTab
                case .pinboards:
                    pinboardsSidebarTab
                case .history:
                    historySidebarTab
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            Divider()

            HStack {
                Text("\(corpus.totalSectionCount.formatted()) sections offline")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Button {
                    corpus.isShowingVolumeManager = true
                } label: {
                    Label("Volumes", systemImage: "books.vertical")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: - Sidebar: Search Tab

    private var searchSidebarTab: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)

                TextField("162(a)(2), 1.141-1, or \"economic effect\"...", text: $windowUI.searchQuery)
                    .textFieldStyle(.plain)
                    .font(.subheadline)
                    .focused($searchFieldFocused)
                    .onSubmit {
                        if let first = windowUI.searchHits.first {
                            openRoute(ProvisionRoute(sectionID: first.summary.id, anchor: first.targetAnchor), inNewTab: false)
                        } else if let target = CitationResolver.parse(windowUI.searchQuery) {
                            openCitation(target, disposition: .currentPane)
                        }
                    }

                if !windowUI.searchQuery.isEmpty {
                    Button {
                        windowUI.searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
            .padding(.horizontal, 12)

            HStack(spacing: 8) {
                Text("Scope")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Picker("", selection: $windowUI.searchScope) {
                    ForEach(SearchScope.allCases) { scope in
                        Text(scope.rawValue).tag(scope)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            Divider()

            if !windowUI.searchHits.isEmpty {
                List(windowUI.searchHits) { hit in
                    let route = ProvisionRoute(sectionID: hit.summary.id, anchor: hit.targetAnchor)
                    Button {
                        openRoute(route, inNewTab: false)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(hit.summary.displayTitle)
                                    .font(.subheadline.weight(.semibold))
                                if let anchor = hit.targetAnchor {
                                    Text("(\(anchor.replacingOccurrences(of: "/", with: ")(")))")
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 4)
                            }
                            if !hit.summary.heading.isEmpty {
                                Text(hit.summary.heading)
                                    .font(.caption.weight(.medium))
                                    .lineLimit(1)
                            }
                            Text(Self.renderSnippet(hit.snippet))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        .padding(.vertical, 3)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("Open") { openRoute(route, inNewTab: false) }
                        Button("Open in New Tab") { openRoute(route, inNewTab: true) }
                        Button("Open in Split View") { document.openInSplitPane(route) }
                        Button("Open in Separate Window") { openWindow(value: route) }
                    }
                }
                .listStyle(.plain)
            } else if windowUI.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Spacer(minLength: 0)
                ContentUnavailableView(
                    "Instant Citation & FTS5 Search",
                    systemImage: "magnifyingglass",
                    description: Text("Type a citation like 351(a), 704(b), or 1.141-1, or search exact phrases in quotes.")
                )
                .padding(.horizontal, 12)
                Spacer(minLength: 0)
            } else {
                Spacer(minLength: 0)
                ContentUnavailableView.search(text: windowUI.searchQuery)
                    .padding(.horizontal, 12)
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: - Sidebar: Browse Tab

    private var browseSidebarTab: some View {
        let groups = windowUI.browseScope == .irc ? corpus.ircGroups : corpus.cfrGroups

        return VStack(spacing: 0) {
            Picker("", selection: $windowUI.browseScope) {
                Text("IRC (26 U.S.C.)").tag(CitationTarget.CorpusKind.irc)
                Text("Regs (26 C.F.R.)").tag(CitationTarget.CorpusKind.cfr)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 12)
            .padding(.bottom, 8)

            Divider()

            List {
                ForEach(groups) { group in
                    let isExpanded = windowUI.expandedBreadcrumbs.contains(group.id)
                    DisclosureGroup(
                        isExpanded: Binding(
                            get: { isExpanded },
                            set: { open in
                                if open {
                                    windowUI.expandedBreadcrumbs.insert(group.id)
                                } else {
                                    windowUI.expandedBreadcrumbs.remove(group.id)
                                }
                            }
                        )
                    ) {
                        ForEach(group.sections) { sec in
                            Button {
                                openRoute(ProvisionRoute(sectionID: sec.id), inNewTab: false)
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(sec.displayTitle)
                                        .font(.caption.weight(.semibold))
                                    if !sec.heading.isEmpty {
                                        Text(sec.heading)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    } label: {
                        Text(group.breadcrumb)
                            .font(.caption.weight(.medium))
                            .lineLimit(2)
                    }
                }
            }
            .listStyle(.sidebar)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: - Sidebar: Pinboards & Notes Tab

    private var pinboardsSidebarTab: some View {
        let _ = windowUI.studyRefreshToken
        let annotated = corpus.database.allAnnotatedSections()
        let bookmarks = corpus.database.bookmarks()

        return Group {
            if annotated.isEmpty && bookmarks.isEmpty && document.pinnedProvisions.isEmpty {
                VStack {
                    Spacer(minLength: 0)
                    ContentUnavailableView(
                        "No Notes or Pins Yet",
                        systemImage: "note.text",
                        description: Text("Add a note or pin any Code or Regulation section to find it here and in Spotlight.")
                    )
                    .padding(.horizontal, 12)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    if !annotated.isEmpty {
                        Section("Notes (\(annotated.count))") {
                            ForEach(annotated) { entry in
                                Button {
                                    windowUI.openNoteSectionID = entry.summary.id
                                    openRoute(ProvisionRoute(sectionID: entry.summary.id), inNewTab: false)
                                } label: {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(entry.summary.displayTitle)
                                            .font(.subheadline.weight(.semibold))
                                        Text(entry.note.trimmingCharacters(in: .whitespacesAndNewlines))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(2)
                                    }
                                    .padding(.vertical, 2)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if !document.pinnedProvisions.isEmpty || !bookmarks.isEmpty {
                        Section("Pinned") {
                            ForEach(document.pinnedProvisions) { pin in
                                let title = corpus.title(forSectionID: pin.route.sectionID)
                                Button {
                                    openRoute(pin.route, inNewTab: false)
                                } label: {
                                    HStack(spacing: 4) {
                                        Text(title)
                                            .font(.subheadline)
                                            .lineLimit(1)
                                        if let anchor = pin.route.anchor {
                                            Text("(\(anchor.replacingOccurrences(of: "/", with: ")(")))")
                                                .font(.caption.monospaced())
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button("Remove Pin", role: .destructive) {
                                        document.togglePin(pin.route)
                                    }
                                }
                            }
                        }
                    }
                }
                .listStyle(.sidebar)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: - Sidebar: History Tab

    private var historySidebarTab: some View {
        let _ = windowUI.studyRefreshToken
        let entries = corpus.database.recentHistory(limit: 100)

        return Group {
            if entries.isEmpty {
                VStack {
                    Spacer(minLength: 0)
                    ContentUnavailableView(
                        "No Recent History",
                        systemImage: "clock",
                        description: Text("Sections you open will appear here.")
                    )
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(entries) { entry in
                        Button {
                            openRoute(ProvisionRoute(sectionID: entry.summary.id, anchor: entry.anchor), inNewTab: false)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.summary.displayTitle)
                                    .font(.subheadline.weight(.semibold))
                                if !entry.summary.heading.isEmpty {
                                    Text(entry.summary.heading)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .listStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: - Detail Reader

    @ViewBuilder
    private var detailContent: some View {
        if let activeTab = document.activeTab {
            readerWorkspace(activeTab: activeTab)
        } else {
            ContentUnavailableView(
                "Select a Provision",
                systemImage: "building.columns",
                description: Text("Search or browse the Internal Revenue Code and Treasury Regulations.")
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private static func renderSnippet(_ rawSnippet: String) -> AttributedString {
        var result = AttributedString()
        var remainder = rawSnippet[...]
        while let openIdx = remainder.firstIndex(of: "«") {
            let before = String(remainder[..<openIdx])
            if !before.isEmpty {
                result.append(AttributedString(before))
            }
            let afterOpen = remainder.index(after: openIdx)
            if let closeIdx = remainder[afterOpen...].firstIndex(of: "»") {
                var boldPart = AttributedString(String(remainder[afterOpen..<closeIdx]))
                boldPart.inlinePresentationIntent = .stronglyEmphasized
                boldPart.foregroundColor = .primary
                result.append(boldPart)
                remainder = remainder[remainder.index(after: closeIdx)...]
            } else {
                result.append(AttributedString(String(remainder[openIdx...])))
                return result
            }
        }
        if !remainder.isEmpty {
            result.append(AttributedString(String(remainder)))
        }
        return result
    }

    private func readerWorkspace(activeTab: ReaderTab) -> some View {
        VStack(spacing: 0) {
            tabBar
            Divider()

            if let split = document.splitPane {
                HStack(spacing: 0) {
                    ProvisionReaderView(
                        route: activeTab.route,
                        document: $document,
                        corpus: corpus,
                        isSplitSecondary: false,
                        initialOpenNote: windowUI.openNoteSectionID == activeTab.route.sectionID,
                        onNavigate: { nextRoute in openRoute(nextRoute, inNewTab: false) },
                        onOpenCitation: { target, disp in _ = openCitation(target, disposition: disp) },
                        onStudyDataChanged: { windowUI.studyRefreshToken &+= 1 }
                    )
                    .frame(minWidth: 320, maxWidth: .infinity)

                    Divider()

                    secondarySplitPaneView(split: split)
                        .frame(minWidth: 320, maxWidth: .infinity)
                }
            } else {
                ProvisionReaderView(
                    route: activeTab.route,
                    document: $document,
                    corpus: corpus,
                    isSplitSecondary: false,
                    initialOpenNote: windowUI.openNoteSectionID == activeTab.route.sectionID,
                    onNavigate: { nextRoute in openRoute(nextRoute, inNewTab: false) },
                    onOpenCitation: { target, disp in _ = openCitation(target, disposition: disp) },
                    onStudyDataChanged: { windowUI.studyRefreshToken &+= 1 }
                )
            }
        }
    }

    private var tabBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 4) {
                Button {
                    document.goBackInActiveTab { corpus.title(forSectionID: $0) }
                } label: {
                    Image(systemName: "chevron.left")
                }
                .disabled(document.activeTab?.backStack.isEmpty ?? true)

                Button {
                    document.goForwardInActiveTab { corpus.title(forSectionID: $0) }
                } label: {
                    Image(systemName: "chevron.right")
                }
                .disabled(document.activeTab?.forwardStack.isEmpty ?? true)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(document.tabs) { tab in
                        let isSelected = (tab.id == document.activeTab?.id)
                        HStack(spacing: 6) {
                            Button {
                                document.activeTabID = tab.id
                            } label: {
                                Text(tab.title)
                                    .font(.caption.weight(isSelected ? .semibold : .regular))
                                    .lineLimit(1)
                            }
                            .buttonStyle(.plain)

                            Button {
                                document.closeTab(tab.id)
                            } label: {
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
                            Button("Open in Separate Window") { openWindow(value: tab.route) }
                            Button("Open in Split View") { document.openInSplitPane(tab.route) }
                            Divider()
                            Button("Close Tab", role: .destructive) { document.closeTab(tab.id) }
                        }
                    }
                }
            }

            Spacer()

            Button {
                toggleSplitPane()
            } label: {
                Image(systemName: document.splitPane == nil ? "rectangle.split.2x1" : "rectangle.split.2x1.fill")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help("Toggle Split View (⇧⌘D)")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.bar)
    }

    private func secondarySplitPaneView(split: SplitPaneState) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Button { document.goBackInSplitPane() } label: { Image(systemName: "chevron.left") }
                    .disabled(split.backStack.isEmpty)
                Button { document.goForwardInSplitPane() } label: { Image(systemName: "chevron.right") }
                    .disabled(split.forwardStack.isEmpty)

                Spacer()

                Button("Tab") {
                    openRoute(split.route, inNewTab: true)
                }
                .font(.caption)

                Button {
                    document.closeSplitPane()
                } label: {
                    Image(systemName: "xmark")
                }
            }
            .buttonStyle(.bordered)
            .controlSize(.mini)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(.bar)

            Divider()

            ProvisionReaderView(
                route: split.route,
                document: $document,
                corpus: corpus,
                isSplitSecondary: true,
                onNavigate: { nextRoute in document.openInSplitPane(nextRoute) },
                onOpenCitation: { target, disp in _ = openCitation(target, disposition: disp) },
                onStudyDataChanged: { windowUI.studyRefreshToken &+= 1 }
            )
        }
    }
}
