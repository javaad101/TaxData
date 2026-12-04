//
//  ReaderWorkspaceView.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import SwiftUI
import TaxData

struct ReaderWorkspaceView: View {
    @AppStorage(ViewVisibilityKey.showTabBar) private var showTabBar: Bool = false

    @Binding var document: TaxWorkflowDocument
    @Bindable var corpus: CorpusController
    @Bindable var windowUI: WindowUIState

    let onOpenRoute: (ProvisionRoute, Bool) -> Void
    let onOpenCitation: (CitationTarget, OpenDisposition) -> Void
    let onPopOutRoute: (ProvisionRoute) -> Void
    let onToggleSplitPane: () -> Void

    var body: some View {
        Group {
            if let activeTab = document.activeTab {
                VStack(spacing: 0) {
                    if showTabBar {
                        ReaderTabStripView(
                            document: $document,
                            onPopOutRoute: onPopOutRoute,
                            onToggleSplitPane: onToggleSplitPane
                        )
                        Divider()
                    }

                    if let split = document.splitPane {
                        HStack(spacing: 0) {
                            ProvisionReaderView(
                                route: activeTab.route,
                                document: $document,
                                corpus: corpus,
                                isSplitSecondary: false,
                                onNavigate: { nextRoute in onOpenRoute(nextRoute, false) },
                                onOpenCitation: onOpenCitation,
                                onStudyDataChanged: { windowUI.studyRefreshToken &+= 1 }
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
                            onStudyDataChanged: { windowUI.studyRefreshToken &+= 1 }
                        )
                    }
                }
            } else {
                Text("No Section Selected")
                    .font(.title2)
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}
