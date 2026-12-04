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

    public init(summary: SectionSummary, snippet: String? = nil, targetAnchor: String? = nil) {
        self.summary = summary
        self.snippet = snippet
        self.targetAnchor = targetAnchor
    }
}

public enum ViewVisibilityKey {
    public static let showTabBar = "view.showTabBar"
    public static let showSectionToolbar = "view.showSectionToolbar"
    public static let showRelatedRegs = "view.showRelatedRegs"
    public static let showSubsectionJumpBar = "view.showSubsectionJumpBar"
    public static let showSectionGutter = "view.showSectionGutter"
    public static let showHistoryNotes = "view.showHistoryNotes"
    public static let showNotesInspector = "view.showNotesInspector"
}

@MainActor
@Observable
public final class WindowUIState {
    public let id = UUID()
    public var sidebarSelection: SidebarSelection = .all
    public var selectedSectionID: String? = nil
    public var favoritesOnly: Bool = false
    public var searchQuery: String = ""
    public var listItems: [ProvisionListItem] = []
    public var searchFocusRequestToken: Int = 0
    public var studyRefreshToken: Int = 0
    public var isShowingNewFolderPrompt: Bool = false

    public init() {}

    public func requestSearchFocus() {
        searchFocusRequestToken &+= 1
    }

    public var isSearching: Bool {
        !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public func scopeTitle(folders: [BookmarkFolder]) -> String {
        switch sidebarSelection {
        case .all:
            return "All"
        case .folder(let folderID):
            return folders.first(where: { $0.id == folderID })?.name ?? "Folder"
        }
    }

    public func reloadList(using database: TaxDatabase) {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)

        let folderID: String? = switch sidebarSelection {
        case .all: nil
        case .folder(let id): id
        }

        if !trimmed.isEmpty {
            let hits = database.scopedSearch(
                trimmed,
                subtitleLetter: nil,
                folderID: folderID,
                favoritesOnly: favoritesOnly,
                limit: 150
            )
            listItems = hits.map {
                ProvisionListItem(
                    summary: $0.summary,
                    snippet: $0.snippet,
                    targetAnchor: $0.targetAnchor
                )
            }
            return
        }

        if let folderID {
            let entries = database.bookmarks(inFolder: folderID)
            var seen = Set<String>()
            let favSet = favoritesOnly ? database.favoriteSectionIDs() : nil
            var items: [ProvisionListItem] = []
            for entry in entries {
                if let favSet, !favSet.contains(entry.summary.id) { continue }
                if seen.insert(entry.summary.id).inserted {
                    items.append(ProvisionListItem(summary: entry.summary, snippet: nil, targetAnchor: entry.anchor))
                }
            }
            listItems = items
        } else {
            let summaries = database.sections(inSubtitle: nil, favoritesOnly: favoritesOnly)
            listItems = summaries.map { ProvisionListItem(summary: $0) }
        }
    }
}

public struct FocusedWindowActions {
    public var focusSearch: @MainActor () -> Void
    public var newTab: @MainActor () -> Void
    public var toggleSplitPane: @MainActor () -> Void
    public var goBack: @MainActor () -> Void
    public var goForward: @MainActor () -> Void
    public var toggleNotes: @MainActor () -> Void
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

public extension FocusedValues {
    @Entry var focusedWindowActions: FocusedWindowActions? = nil
}
