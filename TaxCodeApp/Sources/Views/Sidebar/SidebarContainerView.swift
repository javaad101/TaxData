import SwiftUI
import TaxData

struct SidebarContainerView: View {
    @AppStorage(ViewVisibilityKey.showSidebarFooter) private var showSidebarFooter: Bool = false

    @Binding var document: TaxWorkflowDocument
    @Bindable var corpus: CorpusController
    @Bindable var windowUI: WindowUIState
    var searchFieldFocused: FocusState<Bool>.Binding

    let onOpenRoute: (ProvisionRoute, Bool) -> Void
    let onOpenNote: (String) -> Void
    let onOpenCitation: (CitationTarget, OpenDisposition) -> Void
    let onPopOutRoute: (ProvisionRoute) -> Void

    var body: some View {
        VStack(spacing: 0) {
            SidebarTabBarView(activeTab: $windowUI.activeSidebarTab)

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
                    SearchResultsListView(
                        windowUI: windowUI,
                        searchFieldFocused: searchFieldFocused,
                        onOpenRoute: onOpenRoute,
                        onOpenCitation: onOpenCitation,
                        onOpenInSplitPane: { route in
                            document.openInSplitPane(route)
                        },
                        onPopOutRoute: onPopOutRoute
                    )
                case .browse:
                    BrowseTabView(
                        browseScope: $windowUI.browseScope,
                        ircGroups: corpus.ircGroups,
                        cfrGroups: corpus.cfrGroups,
                        onOpenRoute: { route in
                            onOpenRoute(route, false)
                        }
                    )
                case .pinboards:
                    PinboardsTabView(
                        document: $document,
                        corpus: corpus,
                        refreshToken: windowUI.studyRefreshToken,
                        onOpenNote: onOpenNote,
                        onOpenRoute: { route in
                            onOpenRoute(route, false)
                        }
                    )
                case .history:
                    HistoryTabView(
                        database: corpus.database,
                        refreshToken: windowUI.studyRefreshToken,
                        onOpenRoute: { route in
                            onOpenRoute(route, false)
                        }
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            if showSidebarFooter {
                Divider()

                SidebarFooterBarView(
                    totalSectionCount: corpus.totalSectionCount,
                    onOpenVolumeManager: {
                        corpus.isShowingVolumeManager = true
                    }
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
