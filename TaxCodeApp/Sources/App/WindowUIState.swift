//
//  WindowUIState.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import Foundation
import Observation
import SwiftUI
import TaxData

public enum SidebarSelection: Hashable, Sendable {
    case all
    case folder(String)
}

public struct ProvisionListItem: Identifiable, Hashable, Sendable {
    public var id: String { summary.id }
    public var summary: SectionSummary
    public var snippet: String?
    public var targetAnchor: String?
    public let primaryHeading: String
    public let subheading: String
    public let sectionReference: String
    public let cleanPreview: String

    public init(summary: SectionSummary, snippet: String? = nil, targetAnchor: String? = nil) {
        self.summary = summary
        self.snippet = snippet
        self.targetAnchor = targetAnchor

        let trimmedHeading = summary.heading.trimmingCharacters(in: .whitespacesAndNewlines)
        self.primaryHeading = trimmedHeading.isEmpty ? summary.displayTitle : trimmedHeading

        let parts = summary.breadcrumb
            .components(separatedBy: " › ")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        self.subheading = parts.last ?? (summary.corpus == .irc ? "Internal Revenue Code" : "Treasury Regulations")

        let base = "§ \(summary.number)"
        if let anchor = targetAnchor, !anchor.isEmpty {
            self.sectionReference = "\(base)(\(anchor.replacingOccurrences(of: "/", with: ")(")))"
        } else {
            self.sectionReference = base
        }

        if let snippet, !snippet.isEmpty {
            self.cleanPreview = ""
        } else {
            self.cleanPreview = summary.previewText
                .replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }
}

public enum ViewVisibilityKey {
    public static let showTabBar = "view.showTabBar"
    public static let showSectionToolbar = "view.showSectionToolbar"
    public static let showRelatedRegs = "view.showRelatedRegs"
    public static let showJumpBar = "view.showJumpBar"
    public static let showNestingHighlights = "view.showNestingHighlights"
    public static let showSectionGutter = "view.showSectionGutter"
    public static let showHistoryNotes = "view.showHistoryNotes"
}

@MainActor
@Observable
public final class WindowUIState {
    public let id = UUID()
    public var sidebarSelection: SidebarSelection = .all
    public var selectedSectionID: String? = nil
    public var favoritesOnly: Bool = false
    public var searchQuery: String = ""
    public var submittedSearchQuery: String = ""
    public var listItems: [ProvisionListItem] = []
    public var listScopeID: Int = 0
    public var userFolders: [BookmarkFolder] = []
    public var folderSectionCounts: [String: Int] = [:]
    public var studyRefreshToken: Int = 0
    public var isShowingNewFolderPrompt: Bool = false

    private var itemsByID: [String: ProvisionListItem] = [:]
    private var cachedAllItems: [ProvisionListItem]? = nil
    private var cachedAllByID: [String: ProvisionListItem]? = nil
    private var cachedAllCorpusCount: Int = -1
    private var reloadTask: Task<Void, Never>? = nil
    private var activeComputeTask: Task<([ProvisionListItem], [String: ProvisionListItem]), Never>? = nil
    private var folderRefreshTask: Task<Void, Never>? = nil
    private var reloadGeneration: Int = 0

    public init() {}

    public var isSearching: Bool {
        !submittedSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public func item(forID id: String) -> ProvisionListItem? {
        itemsByID[id]
    }

    public func scopeTitle(folders: [BookmarkFolder]) -> String {
        switch sidebarSelection {
        case .all:
            return "All"
        case .folder(let folderID):
            return folders.first(where: { $0.id == folderID })?.name ?? "Folder"
        }
    }

    public func refreshFolders(using database: TaxDatabase) {
        folderRefreshTask?.cancel()
        folderRefreshTask = Task { @MainActor [weak self] in
            let fetched = await Task.detached(priority: .userInitiated) {
                (database.userFolders(), database.folderSectionCounts())
            }.value
            guard let self, !Task.isCancelled else { return }
            self.userFolders = fetched.0
            self.folderSectionCounts = fetched.1
        }
    }

    public func triggerReload(using database: TaxDatabase, corpusTotalCount: Int) {
        reloadTask?.cancel()
        reloadTask = Task { @MainActor [weak self] in
            guard let self else { return }
            _ = await self.reloadListAsync(using: database, corpusTotalCount: corpusTotalCount)
        }
    }

    @discardableResult
    public func reloadListAsync(using database: TaxDatabase, corpusTotalCount: Int) async -> Bool {
        activeComputeTask?.cancel()
        reloadGeneration &+= 1
        let gen = reloadGeneration

        let trimmed = submittedSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let folderID: String? = switch sidebarSelection {
        case .all: nil
        case .folder(let id): id
        }
        let favOnly = favoritesOnly

        if trimmed.isEmpty && folderID == nil && !favOnly,
           let cached = cachedAllItems,
           let cachedMap = cachedAllByID,
           cachedAllCorpusCount == corpusTotalCount {
            listItems = cached
            itemsByID = cachedMap
            listScopeID &+= 1
            return true
        }

        let computeTask = Task.detached(priority: .userInitiated) { () -> ([ProvisionListItem], [String: ProvisionListItem]) in
            let items: [ProvisionListItem]
            if !trimmed.isEmpty {
                let hits = database.scopedSearch(
                    trimmed,
                    subtitleLetter: nil,
                    folderID: folderID,
                    favoritesOnly: favOnly,
                    limit: 150
                )
                items = hits.map {
                    ProvisionListItem(
                        summary: $0.summary,
                        snippet: $0.snippet,
                        targetAnchor: $0.targetAnchor
                    )
                }
            } else if let folderID {
                let entries = database.bookmarks(inFolder: folderID)
                var seen = Set<String>()
                let favSet = favOnly ? database.favoriteSectionIDs() : nil
                var built: [ProvisionListItem] = []
                for entry in entries {
                    if let favSet, !favSet.contains(entry.summary.id) { continue }
                    if seen.insert(entry.summary.id).inserted {
                        built.append(ProvisionListItem(summary: entry.summary, snippet: nil, targetAnchor: entry.anchor))
                    }
                }
                items = built
            } else {
                let summaries = database.sections(inSubtitle: nil, favoritesOnly: favOnly)
                items = summaries.map { ProvisionListItem(summary: $0) }
            }

            var byID: [String: ProvisionListItem] = [:]
            byID.reserveCapacity(items.count)
            for item in items {
                byID[item.id] = item
            }
            return (items, byID)
        }
        activeComputeTask = computeTask
        let (items, byID) = await computeTask.value

        guard gen == reloadGeneration, !Task.isCancelled else { return false }

        if trimmed.isEmpty && folderID == nil && !favOnly {
            cachedAllItems = items
            cachedAllByID = byID
            cachedAllCorpusCount = corpusTotalCount
        }
        listItems = items
        itemsByID = byID
        listScopeID &+= 1
        return true
    }
}

public struct FocusedWindowActions {
    public var newFolder: @MainActor () -> Void
    public var newTab: @MainActor () -> Void
    public var toggleSplitPane: @MainActor () -> Void
    public var goBack: @MainActor () -> Void
    public var goForward: @MainActor () -> Void
    public var togglePin: @MainActor () -> Void
    public var previousSection: @MainActor () -> Void
    public var nextSection: @MainActor () -> Void
    public var openInNewWindow: @MainActor () -> Void
    public var canNewTab: Bool
    public var canGoBack: Bool
    public var canGoForward: Bool
    public var canToggleSectionActions: Bool
    public var isCurrentPinned: Bool
    public var canGoPreviousSection: Bool
    public var canGoNextSection: Bool
}

public struct FocusedReaderActions {
    public var openFindInSection: @MainActor () -> Void
    public var findNext: @MainActor () -> Void
    public var findPrevious: @MainActor () -> Void
    public var canStepMatches: Bool
}

public extension FocusedValues {
    @Entry var focusedWindowActions: FocusedWindowActions? = nil
    @Entry var focusedReaderActions: FocusedReaderActions? = nil
}
