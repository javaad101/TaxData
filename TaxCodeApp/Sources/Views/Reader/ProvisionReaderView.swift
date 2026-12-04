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
    @AppStorage(ViewVisibilityKey.showSubsectionJumpBar) private var showSubsectionJumpBar: Bool = false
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
    @State private var relatedRegs: [SectionSummary] = []
    @State private var parentIRC: SectionSummary?
    @State private var adjacent: (previous: SectionSummary?, next: SectionSummary?) = (nil, nil)
    @State private var hasSectionNote: Bool = false
    @State private var inSectionFilter: String = ""
    @State private var highlightedAnchor: String?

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

    @ViewBuilder
    private func loadedBody(record: SectionRecord) -> some View {
        ScrollViewReader { proxy in
            VStack(spacing: 0) {
                SectionHeaderBarView(
                    summary: record.summary,
                    fontSize: readerFontSize,
                    showToolbar: showSectionToolbar,
                    filterText: $inSectionFilter,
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

                if showSubsectionJumpBar {
                    SubsectionJumpBarView(
                        anchors: jumpAnchors(for: record.provision),
                        highlightedAnchor: highlightedAnchor,
                        onSelect: { subVal in
                            highlightedAnchor = subVal
                            proxy.scrollTo("anchor:\(subVal)", anchor: .top)
                        }
                    )
                }

                let contentLeadingPadding: CGFloat = showSectionGutter
                    ? ProvisionBodySheetView.gutterWidth + 15
                    : 16

                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ProvisionBodySheetView(
                            blocks: compiledBlocks,
                            fontSize: readerFontSize,
                            showGutter: showSectionGutter,
                            highlightedAnchor: highlightedAnchor,
                            filterQueryLowercased: inSectionFilter.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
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
            }
            .onChange(of: compiledBlocks.count) { _, _ in
                scrollToRouteAnchor(proxy: proxy)
            }
            .onChange(of: route.anchor) { _, _ in
                scrollToRouteAnchor(proxy: proxy)
            }
        }
    }

    private func jumpAnchors(for provision: Provision) -> [String] {
        if !provision.children.isEmpty {
            return provision.children.compactMap { Provision.normalizeDesignator($0.value ?? $0.number) }
        }
        var seen = Set<String>()
        var out: [String] = []
        for block in compiledBlocks {
            if let tok = block.anchorPath,
               tok.count == 1,
               let ch = tok.first, ch.isLowercase,
               seen.insert(tok).inserted {
                out.append(tok)
            }
        }
        return out
    }

    // MARK: - Async Off-Main-Thread Section Load + Flat Block Compilation

    private func loadSectionAsync(sectionID: String, initialAnchor: String?) async {
        highlightedAnchor = initialAnchor
        let db = corpus.database
        let loaded = await Task.detached(priority: .userInitiated) { () -> (
            SectionRecord?,
            [RenderedProvisionBlock],
            (previous: SectionSummary?, next: SectionSummary?),
            [SectionSummary],
            SectionSummary?,
            String
        ) in
            guard let rec = db.sectionRecord(forID: sectionID) else {
                return (nil, [], (nil, nil), [], nil, "")
            }
            let blocks = ProvisionBlockCompiler.compile(
                sectionID: rec.summary.id,
                provision: rec.provision,
                corpus: rec.summary.corpus
            )
            let adj = db.adjacentSections(around: rec.summary)
            let savedNote = db.userNote(for: sectionID)
            if rec.summary.corpus == .irc {
                let regs = db.relatedRegulations(forIRCSection: rec.summary.number)
                return (rec, blocks, adj, regs, nil, savedNote)
            } else {
                let parent = rec.summary.parentIRC.flatMap {
                    db.resolve(CitationTarget(corpus: .irc, sectionNumber: $0))
                }
                return (rec, blocks, adj, [], parent, savedNote)
            }
        }.value

        guard !Task.isCancelled else { return }
        record = loaded.0
        compiledBlocks = loaded.1
        adjacent = loaded.2
        relatedRegs = loaded.3
        parentIRC = loaded.4
        let docNote = document?.wrappedValue.note(for: sectionID)
        let docNotePlain = docNote.map { String($0.characters) } ?? ""
        let effectiveNote = loaded.5.isEmpty ? docNotePlain : loaded.5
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
