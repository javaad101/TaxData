import SwiftUI
import TaxData

struct SearchResultsListView: View {
    @AppStorage(ViewVisibilityKey.showSearchScope) private var showSearchScope: Bool = false

    @Bindable var windowUI: WindowUIState
    var searchFieldFocused: FocusState<Bool>.Binding

    let onOpenRoute: (ProvisionRoute, Bool) -> Void
    let onOpenCitation: (CitationTarget, OpenDisposition) -> Void
    let onOpenInSplitPane: (ProvisionRoute) -> Void
    let onPopOutRoute: (ProvisionRoute) -> Void

    var body: some View {
        VStack(spacing: 0) {
            SearchInputBoxView(
                query: $windowUI.searchQuery,
                isFocused: searchFieldFocused,
                onSubmit: {
                    if let first = windowUI.searchHits.first {
                        onOpenRoute(ProvisionRoute(sectionID: first.summary.id, anchor: first.targetAnchor), false)
                    } else if let target = CitationResolver.parse(windowUI.searchQuery) {
                        onOpenCitation(target, .currentPane)
                    }
                }
            )
            .padding(.bottom, showSearchScope ? 0 : 8)

            if showSearchScope {
                SearchScopeBoxView(scope: $windowUI.searchScope)
            }

            Divider()

            if !windowUI.searchHits.isEmpty {
                List(windowUI.searchHits) { hit in
                    let route = ProvisionRoute(sectionID: hit.summary.id, anchor: hit.targetAnchor)
                    SearchResultRowView(
                        hit: hit,
                        onOpen: { onOpenRoute(route, false) },
                        onOpenNewTab: { onOpenRoute(route, true) },
                        onOpenInSplitPane: { onOpenInSplitPane(route) },
                        onPopOut: { onPopOutRoute(route) }
                    )
                }
                .listStyle(.plain)
            } else if windowUI.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Spacer(minLength: 0)
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 32, weight: .light))
                    .foregroundStyle(.tertiary)
                    .accessibilityLabel("Search")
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
}
