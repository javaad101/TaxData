import SwiftUI
import TaxData

struct ReaderWorkspaceView: View {
    @Binding var document: TaxWorkflowDocument
    @Bindable var corpus: CorpusController
    @Bindable var windowUI: WindowUIState

    let onOpenRoute: (ProvisionRoute, Bool) -> Void
    let onOpenCitation: (CitationTarget, OpenDisposition) -> Void
    let onPopOutRoute: (ProvisionRoute) -> Void
    let onToggleSplitPane: () -> Void
    let onToggleNotes: () -> Void

    var body: some View {
        if let activeTab = document.activeTab {
            VStack(spacing: 0) {
                ReaderTabStripView(
                    document: $document,
                    corpus: corpus,
                    onPopOutRoute: onPopOutRoute,
                    onToggleSplitPane: onToggleSplitPane
                )
                Divider()

                if let split = document.splitPane {
                    HStack(spacing: 0) {
                        ProvisionReaderView(
                            route: activeTab.route,
                            document: $document,
                            corpus: corpus,
                            isSplitSecondary: false,
                            onNavigate: { nextRoute in onOpenRoute(nextRoute, false) },
                            onOpenCitation: onOpenCitation,
                            onStudyDataChanged: { windowUI.studyRefreshToken &+= 1 },
                            onToggleNotes: onToggleNotes
                        )
                        .frame(minWidth: 320, maxWidth: .infinity)

                        Divider()

                        SecondarySplitPaneView(
                            split: split,
                            document: $document,
                            corpus: corpus,
                            onOpenRouteInNewTab: { route in onOpenRoute(route, true) },
                            onOpenCitation: onOpenCitation,
                            onStudyDataChanged: { windowUI.studyRefreshToken &+= 1 }
                        )
                        .frame(minWidth: 320, maxWidth: .infinity)
                    }
                } else {
                    ProvisionReaderView(
                        route: activeTab.route,
                        document: $document,
                        corpus: corpus,
                        isSplitSecondary: false,
                        onNavigate: { nextRoute in onOpenRoute(nextRoute, false) },
                        onOpenCitation: onOpenCitation,
                        onStudyDataChanged: { windowUI.studyRefreshToken &+= 1 },
                        onToggleNotes: onToggleNotes
                    )
                }
            }
        } else {
            ContentUnavailableView(
                "Select a Provision",
                systemImage: "building.columns",
                description: Text("Search or browse the Internal Revenue Code and Treasury Regulations.")
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
