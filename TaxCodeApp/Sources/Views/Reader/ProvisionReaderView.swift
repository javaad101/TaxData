//
//  ProvisionReaderView.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import SwiftUI
import TaxData

public struct ProvisionReaderView: View {
    @Environment(\.openWindow) private var openWindow
    @AppStorage("readerFontSize") private var readerFontSize: Double = 16.0
    @AppStorage(ViewVisibilityKey.showSectionToolbar) private var showSectionToolbar: Bool = false
    @AppStorage(ViewVisibilityKey.showRelatedRegs) private var showRelatedRegs: Bool = false
    @AppStorage(ViewVisibilityKey.showJumpBar) private var showJumpBar: Bool = true
    @AppStorage(ViewVisibilityKey.showNestingHighlights) private var showNestingHighlights: Bool = true
    @AppStorage(ViewVisibilityKey.showSectionGutter) private var showSectionGutter: Bool = false
    @AppStorage(ViewVisibilityKey.showHistoryNotes) private var showHistoryNotes: Bool = false

    public let route: ProvisionRoute
    public var document: Binding<TaxWorkflowDocument>?
    public let corpus: CorpusController
    public let isSplitSecondary: Bool
    public let isPopOutWindow: Bool
    public let onNavigate: (ProvisionRoute) -> Void
    public let onOpenCitation: ((CitationTarget, OpenDisposition) -> Void)?
    public var onStudyDataChanged: (() -> Void)? = nil
    public var onToggleNotes: (() -> Void)? = nil

    @State private var record: SectionRecord?
    @State private var compiledBlocks: [RenderedProvisionBlock] = []
    @State private var blockIndexByID: [String: Int] = [:]
    @State private var outlineRoots: [JumpOutlineNode] = []
    @State private var activeScopeChain: [ScopeFrame] = []
    @State private var siblingSections: [SectionSummary] = []
    @State private var relatedRegs: [SectionSummary] = []
    @State private var parentIRC: SectionSummary?
    @State private var adjacent: (previous: SectionSummary?, next: SectionSummary?) = (nil, nil)
    @State private var hasSectionNote: Bool = false
    @State private var highlightedAnchor: String?
    @State private var hoveredBlockID: String? = nil
    @State private var hoveredAnchorPath: String? = nil

    @FocusState private var isContentAreaFocused: Bool
    @FocusState private var isFindFieldFocused: Bool
    @State private var isTextViewFocused: Bool = false
    @State private var isFindBarVisible: Bool = false
    @State private var findQuery: String = ""
    @State private var findMatches: [InSectionSearchMatch] = []
    @State private var activeMatchIndex: Int = 0

    public init(
        route: ProvisionRoute,
        document: Binding<TaxWorkflowDocument>? = nil,
        corpus: CorpusController,
        isSplitSecondary: Bool = false,
        isPopOutWindow: Bool = false,
        onNavigate: @escaping (ProvisionRoute) -> Void,
        onOpenCitation: ((CitationTarget, OpenDisposition) -> Void)? = nil,
        onStudyDataChanged: (() -> Void)? = nil,
        onToggleNotes: (() -> Void)? = nil
    ) {
        self.route = route
        self.document = document
        self.corpus = corpus
        self.isSplitSecondary = isSplitSecondary
        self.isPopOutWindow = isPopOutWindow
        self.onNavigate = onNavigate
        self.onOpenCitation = onOpenCitation
        self.onStudyDataChanged = onStudyDataChanged
        self.onToggleNotes = onToggleNotes
    }

    private var isRoutePinned: Bool {
        guard let doc = document?.wrappedValue else { return false }
        return doc.isPinned(route) || doc.hasAnyPin(forSectionID: route.sectionID)
    }

    public var body: some View {
        Group {
            if let record {
                loadedBody(record: record)
            } else {
                Color.clear
            }
        }
        .task(id: route.sectionID) {
            await loadSectionAsync(sectionID: route.sectionID, initialAnchor: route.anchor)
        }
        .onChange(of: route.anchor) { _, newAnchor in
            highlightedAnchor = newAnchor
        }
        .environment(\.openURL, OpenURLAction { url in
            handleCitationURL(url)
        })
    }

    private var isReaderFocused: Bool {
        isContentAreaFocused || isTextViewFocused || isFindFieldFocused
    }

    private var activeMatch: InSectionSearchMatch? {
        guard !findMatches.isEmpty, activeMatchIndex >= 0, activeMatchIndex < findMatches.count else {
            return nil
        }
        return findMatches[activeMatchIndex]
    }

    @ViewBuilder
    private func loadedBody(record: SectionRecord) -> some View {
        ScrollViewReader { proxy in
            VStack(spacing: 0) {
                SectionHeaderBarView(
                    summary: record.summary,
                    fontSize: readerFontSize,
                    showToolbar: showSectionToolbar,
                    filterText: $findQuery,
                    readerFontSize: $readerFontSize,
                    canGoPrevious: adjacent.previous != nil,
                    canGoNext: adjacent.next != nil,
                    isPinned: isRoutePinned,
                    hasSectionNote: hasSectionNote,
                    showPinControl: document != nil,
                    showSplitControl: document != nil && !isPopOutWindow && !isSplitSecondary,
                    onPrevious: {
                        if let prev = adjacent.previous {
                            onNavigate(ProvisionRoute(sectionID: prev.id))
                        }
                    },
                    onNext: {
                        if let next = adjacent.next {
                            onNavigate(ProvisionRoute(sectionID: next.id))
                        }
                    },
                    onTogglePin: {
                        guard let document else { return }
                        document.wrappedValue.togglePin(route)
                        let db = corpus.database
                        if let folderID = db.bookmarkFolders().first?.id {
                            _ = try? db.toggleBookmark(sectionID: route.sectionID, folderID: folderID, anchor: route.anchor)
                            onStudyDataChanged?()
                        }
                    },
                    onToggleNotes: {
                        onToggleNotes?()
                    },
                    onSplit: {
                        guard let document else { return }
                        let companion = corpus.defaultCompanionRoute(for: route)
                        document.wrappedValue.openInSplitPane(companion)
                    },
                    onNewWindow: {
                        openWindow(value: route)
                    }
                )

                Divider()

                if showRelatedRegs {
                    RelatedRegsStripView(
                        summary: record.summary,
                        relatedRegs: relatedRegs,
                        parentIRC: parentIRC,
                        onOpenRelated: { targetRoute in
                            if let document, !isPopOutWindow && !isSplitSecondary {
                                document.wrappedValue.openInSplitPane(targetRoute)
                            } else {
                                onNavigate(targetRoute)
                            }
                        }
                    )
                }

                if showJumpBar {
                    SectionJumpBarView(
                        summary: record.summary,
                        siblingSections: siblingSections,
                        relatedRegs: relatedRegs,
                        parentIRC: parentIRC,
                        outlineRoots: outlineRoots,
                        activeScopeChain: activeScopeChain,
                        onNavigateSection: { targetRoute in
                            onNavigate(targetRoute)
                        },
                        onJumpToBlock: { blockID, anchorPath in
                            highlightedAnchor = anchorPath
                            if let idx = blockIndexByID[blockID], idx < compiledBlocks.count {
                                activeScopeChain = compiledBlocks[idx].scopeChain
                            }
                            withAnimation(.easeInOut(duration: 0.18)) {
                                proxy.scrollTo(blockID, anchor: .top)
                            }
                        },
                        onJumpToTop: {
                            highlightedAnchor = nil
                            activeScopeChain = []
                            withAnimation(.easeInOut(duration: 0.18)) {
                                proxy.scrollTo("section-top", anchor: .top)
                            }
                        }
                    )
                }

                if isFindBarVisible {
                    InSectionFindBarView(
                        query: $findQuery,
                        sectionTitle: record.summary.displayTitle,
                        matchCount: findMatches.count,
                        activeMatchIndex: activeMatchIndex,
                        isFindFieldFocused: $isFindFieldFocused,
                        onNext: { stepMatch(delta: 1, proxy: proxy) },
                        onPrevious: { stepMatch(delta: -1, proxy: proxy) },
                        onClose: { closeInSectionFind() }
                    )
                }

                let contentLeadingPadding: CGFloat = showSectionGutter
                    ? ProvisionBodySheetView.gutterWidth + 15
                    : 16

                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Color.clear
                            .frame(height: 0)
                            .id("section-top")

                        ProvisionBodySheetView(
                            blocks: compiledBlocks,
                            fontSize: readerFontSize,
                            showGutter: showSectionGutter,
                            showNestingHighlights: showNestingHighlights,
                            hoveredAnchorPath: hoveredAnchorPath,
                            hoveredRootBlockID: hoveredAnchorPath == nil ? hoveredBlockID : nil,
                            highlightedAnchor: highlightedAnchor,
                            searchQuery: findQuery,
                            activeMatch: activeMatch,
                            onSelectBlock: { block in
                                isContentAreaFocused = true
                                activeScopeChain = block.scopeChain
                            },
                            onHoverBlock: { block, hovering in
                                handleBlockHover(block: block, hovering: hovering)
                            },
                            onFindInSection: {
                                openInSectionFind()
                            },
                            onTextViewFocusChange: { focused in
                                isTextViewFocused = focused
                            },
                            onOpenCitation: { target, disposition in
                                openTarget(target, disposition: disposition)
                            },
                            onPopOutCitation: { target in
                                if let sec = corpus.database.resolve(target) {
                                    openWindow(value: ProvisionRoute(sectionID: sec.id, anchor: target.subsectionAnchor))
                                }
                            }
                        )

                        if showHistoryNotes && !record.provision.notes.isEmpty {
                            Divider()
                            HistoryAndStatutoryNotesView(
                                notes: record.provision.notes,
                                fontSize: readerFontSize
                            )
                            .padding(.leading, contentLeadingPadding)
                            .padding(.trailing, 20)
                            .padding(.vertical, 14)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .onScrollTargetVisibilityChange(idType: String.self, threshold: 0.01) { visibleIDs in
                    updateActiveScope(from: visibleIDs)
                }
                .onHover { hovering in
                    if !hovering {
                        hoveredBlockID = nil
                        hoveredAnchorPath = nil
                    }
                }
                .focusable(true)
                .focused($isContentAreaFocused)
                .focusEffectDisabled()
                .overlay {
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(Color.accentColor.opacity(isContentAreaFocused ? 0.40 : 0), lineWidth: 1.5)
                        .padding(2)
                        .allowsHitTesting(false)
                }
                .simultaneousGesture(
                    TapGesture().onEnded {
                        isContentAreaFocused = true
                    }
                )
                .onKeyPress(phases: .down) { press in
                    if press.modifiers == .control && press.key == KeyEquivalent("f") {
                        openInSectionFind()
                        return .handled
                    }
                    if press.key == .escape && isFindBarVisible {
                        closeInSectionFind()
                        return .handled
                    }
                    return .ignored
                }
            }
            .focusedValue(\.focusedReaderActions, isReaderFocused ? makeFocusedReaderActions(proxy: proxy) : nil)
            .onChange(of: findQuery) { _, newValue in
                if !newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isFindBarVisible {
                    isFindBarVisible = true
                }
                recomputeFindMatches(proxy: proxy, jumpToFirst: true)
            }
            .onChange(of: showSectionGutter) { _, _ in
                recomputeFindMatches(proxy: proxy, jumpToFirst: false)
            }
            .onChange(of: compiledBlocks.count) { _, _ in
                scrollToRouteAnchor(proxy: proxy)
                recomputeFindMatches(proxy: proxy, jumpToFirst: false)
            }
            .onChange(of: route.anchor) { _, _ in
                scrollToRouteAnchor(proxy: proxy)
            }
        }
    }

    private func makeFocusedReaderActions(proxy: ScrollViewProxy) -> FocusedReaderActions {
        FocusedReaderActions(
            openFindInSection: { openInSectionFind() },
            findNext: { stepMatch(delta: 1, proxy: proxy) },
            findPrevious: { stepMatch(delta: -1, proxy: proxy) },
            canStepMatches: !findMatches.isEmpty
        )
    }

    private func openInSectionFind() {
        isFindBarVisible = true
        Task { @MainActor in
            isFindFieldFocused = true
        }
    }

    private func closeInSectionFind() {
        isFindBarVisible = false
        findQuery = ""
        findMatches = []
        activeMatchIndex = 0
        isContentAreaFocused = true
    }

    private func recomputeFindMatches(proxy: ScrollViewProxy, jumpToFirst: Bool) {
        let trimmed = findQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            findMatches = []
            activeMatchIndex = 0
            return
        }
        let matches = InSectionSearchEngine.findMatches(
            query: trimmed,
            in: compiledBlocks,
            showGutter: showSectionGutter
        )
        findMatches = matches
        guard !matches.isEmpty else {
            activeMatchIndex = 0
            return
        }
        if jumpToFirst || activeMatchIndex >= matches.count {
            activeMatchIndex = 0
        }
        scrollToMatch(at: activeMatchIndex, proxy: proxy)
    }

    private func stepMatch(delta: Int, proxy: ScrollViewProxy) {
        guard !findMatches.isEmpty else { return }
        let count = findMatches.count
        activeMatchIndex = ((activeMatchIndex + delta) % count + count) % count
        scrollToMatch(at: activeMatchIndex, proxy: proxy)
    }

    private func scrollToMatch(at index: Int, proxy: ScrollViewProxy) {
        guard index >= 0, index < findMatches.count else { return }
        let match = findMatches[index]
        if match.blockIndex < compiledBlocks.count {
            activeScopeChain = compiledBlocks[match.blockIndex].scopeChain
        }
        withAnimation(.easeInOut(duration: 0.14)) {
            proxy.scrollTo(match.blockID, anchor: .center)
        }
    }

    private func handleBlockHover(block: RenderedProvisionBlock, hovering: Bool) {
        if hovering {
            hoveredBlockID = block.id
            hoveredAnchorPath = block.scopeChain.last?.anchorPath
        } else if hoveredBlockID == block.id {
            hoveredBlockID = nil
            hoveredAnchorPath = nil
        }
    }

    private func updateActiveScope(from visibleIDs: [String]) {
        var bestIndex = Int.max
        var bestBlock: RenderedProvisionBlock?
        for id in visibleIDs {
            if let idx = blockIndexByID[id], idx < bestIndex {
                bestIndex = idx
                bestBlock = compiledBlocks[idx]
            }
        }
        if let bestBlock, bestBlock.scopeChain != activeScopeChain {
            activeScopeChain = bestBlock.scopeChain
        }
    }

    // MARK: - Async Off-Main-Thread Section Load + Flat Block Compilation

    private func loadSectionAsync(sectionID: String, initialAnchor: String?) async {
        highlightedAnchor = initialAnchor
        hoveredBlockID = nil
        hoveredAnchorPath = nil
        let db = corpus.database
        let loaded = await Task.detached(priority: .userInitiated) { () -> (
            SectionRecord?,
            [RenderedProvisionBlock],
            [String: Int],
            [JumpOutlineNode],
            (previous: SectionSummary?, next: SectionSummary?),
            [SectionSummary],
            SectionSummary?,
            String
        ) in
            guard let rec = db.sectionRecord(forID: sectionID) else {
                return (nil, [], [:], [], (nil, nil), [], nil, "")
            }
            let blocks = ProvisionBlockCompiler.compile(
                sectionID: rec.summary.id,
                provision: rec.provision,
                corpus: rec.summary.corpus
            )
            var idxMap: [String: Int] = [:]
            idxMap.reserveCapacity(blocks.count)
            for (idx, blk) in blocks.enumerated() {
                idxMap[blk.id] = idx
            }
            let outline = ProvisionBlockCompiler.buildOutline(from: blocks)
            let adj = db.adjacentSections(around: rec.summary)
            let savedNote = db.userNote(for: sectionID)
            if rec.summary.corpus == .irc {
                let regs = db.relatedRegulations(forIRCSection: rec.summary.number)
                return (rec, blocks, idxMap, outline, adj, regs, nil, savedNote)
            } else {
                let parent = rec.summary.parentIRC.flatMap {
                    db.resolve(CitationTarget(corpus: .irc, sectionNumber: $0))
                }
                return (rec, blocks, idxMap, outline, adj, [], parent, savedNote)
            }
        }.value

        guard !Task.isCancelled else { return }
        record = loaded.0
        compiledBlocks = loaded.1
        blockIndexByID = loaded.2
        outlineRoots = loaded.3
        adjacent = loaded.4
        relatedRegs = loaded.5
        parentIRC = loaded.6

        if let summary = loaded.0?.summary {
            let cachedGroups = summary.corpus == .irc ? corpus.ircGroups : corpus.cfrGroups
            let groups = cachedGroups.isEmpty ? db.hierarchyGroups(for: summary.corpus) : cachedGroups
            siblingSections = groups.first(where: { $0.breadcrumb == summary.breadcrumb })?.sections ?? []
        } else {
            siblingSections = []
        }

        if let anchor = initialAnchor,
           let matchedBlock = loaded.1.first(where: { $0.anchorPath == anchor || $0.id == "anchor:\(anchor)" }) {
            activeScopeChain = matchedBlock.scopeChain
        } else {
            activeScopeChain = []
        }

        let docNote = document?.wrappedValue.note(for: sectionID)
        let docNotePlain = docNote.map { String($0.characters) } ?? ""
        let effectiveNote = loaded.7.isEmpty ? docNotePlain : loaded.7
        hasSectionNote = !effectiveNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func scrollToRouteAnchor(proxy: ScrollViewProxy) {
        guard let anchor = route.anchor, !anchor.isEmpty else { return }
        highlightedAnchor = anchor
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(30))
            proxy.scrollTo("anchor:\(anchor)", anchor: .top)
        }
    }

    private func handleCitationURL(_ url: URL) -> OpenURLAction.Result {
        guard url.scheme == "taxlaw" else { return .systemAction }
        let raw = url.absoluteString
            .replacingOccurrences(of: "taxlaw://cite/", with: "")
            .removingPercentEncoding ?? ""
        if let target = CitationResolver.parse(raw) {
            openTarget(target, disposition: .currentPane)
        }
        return .handled
    }

    private func openTarget(_ target: CitationTarget, disposition: OpenDisposition) {
        if disposition == .currentPane, let matched = corpus.database.resolve(target) {
            onNavigate(ProvisionRoute(sectionID: matched.id, anchor: target.subsectionAnchor))
        } else if let onOpenCitation {
            onOpenCitation(target, disposition)
        } else if let matched = corpus.database.resolve(target) {
            openWindow(value: ProvisionRoute(sectionID: matched.id, anchor: target.subsectionAnchor))
        }
    }
}
