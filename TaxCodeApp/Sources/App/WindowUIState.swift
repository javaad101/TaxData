import Foundation
import Observation
import SwiftUI
import TaxData

public enum SidebarTab: String, CaseIterable, Identifiable, Hashable, Sendable {
    case search = "Search"
    case browse = "Browse"
    case pinboards = "Pinboards"
    case history = "History"

    public var id: String { rawValue }
}

@MainActor
@Observable
public final class WindowUIState {
    public let id = UUID()
    public var activeSidebarTab: SidebarTab = .search
    public var searchQuery: String = ""
    public var searchScope: SearchScope = .all
    public var searchHits: [SearchHit] = []
    public var browseScope: CitationTarget.CorpusKind = .irc
    public var expandedBreadcrumbs: Set<String> = []
    public var searchFocusRequestToken: Int = 0
    public var openNoteSectionID: String? = nil
    public var studyRefreshToken: Int = 0

    public init() {}

    public func requestSearchFocus() {
        activeSidebarTab = .search
        searchFocusRequestToken &+= 1
    }

    public func updateSearch(using database: TaxDatabase) {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            searchHits = []
            return
        }
        searchHits = database.search(trimmed, scope: searchScope, limit: 100)
    }
}

public struct FocusedWindowActions {
    public var focusSearch: @MainActor () -> Void
    public var newTab: @MainActor () -> Void
    public var toggleSplitPane: @MainActor () -> Void
    public var goBack: @MainActor () -> Void
    public var goForward: @MainActor () -> Void
    public var canNewTab: Bool
    public var canGoBack: Bool
    public var canGoForward: Bool
}

public extension FocusedValues {
    @Entry var focusedWindowActions: FocusedWindowActions? = nil
}
