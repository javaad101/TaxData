import SwiftUI

struct ReaderTabStripView: View {
    @AppStorage(ViewVisibilityKey.showTabBar) private var showTabBar: Bool = false

    @Binding var document: TaxWorkflowDocument
    let corpus: CorpusController
    let onPopOutRoute: (ProvisionRoute) -> Void
    let onToggleSplitPane: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            BackForwardGlassPillView(
                canGoBack: !(document.activeTab?.backStack.isEmpty ?? true),
                canGoForward: !(document.activeTab?.forwardStack.isEmpty ?? true),
                onGoBack: {
                    document.goBackInActiveTab { corpus.title(forSectionID: $0) }
                },
                onGoForward: {
                    document.goForwardInActiveTab { corpus.title(forSectionID: $0) }
                }
            )

            if showTabBar {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(document.tabs) { tab in
                            ReaderTabPillView(
                                tab: tab,
                                isSelected: tab.id == document.activeTab?.id,
                                onSelect: { document.activeTabID = tab.id },
                                onClose: { document.closeTab(tab.id) },
                                onPopOut: { onPopOutRoute(tab.route) },
                                onOpenInSplitPane: { document.openInSplitPane(tab.route) }
                            )
                        }
                    }
                }
            }

            Spacer()

            if showTabBar {
                SplitPaneToggleButtonView(
                    isSplitOpen: document.splitPane != nil,
                    action: onToggleSplitPane
                )
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.bar)
    }
}
