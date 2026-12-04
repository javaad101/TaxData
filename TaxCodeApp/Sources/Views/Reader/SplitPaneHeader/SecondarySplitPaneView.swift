//
//  SecondarySplitPaneView.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import SwiftUI
import TaxData

struct SecondarySplitPaneView: View {
    let split: SplitPaneState
    @Binding var document: TaxWorkflowDocument
    let corpus: CorpusController
    let onOpenRouteInNewTab: (ProvisionRoute) -> Void
    let onOpenCitation: (CitationTarget, OpenDisposition) -> Void
    let onStudyDataChanged: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                BackForwardGlassPillView(
                    canGoBack: !split.backStack.isEmpty,
                    canGoForward: !split.forwardStack.isEmpty,
                    onGoBack: { document.goBackInSplitPane() },
                    onGoForward: { document.goForwardInSplitPane() }
                )

                Spacer()

                Button("Tab") {
                    onOpenRouteInNewTab(split.route)
                }
                .font(.caption)
                .buttonStyle(.bordered)
                .controlSize(.mini)

                Button {
                    document.closeSplitPane()
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(.bar)

            Divider()

            ProvisionReaderView(
                route: split.route,
                document: $document,
                corpus: corpus,
                isSplitSecondary: true,
                onNavigate: { nextRoute in document.openInSplitPane(nextRoute) },
                onOpenCitation: onOpenCitation,
                onStudyDataChanged: onStudyDataChanged
            )
        }
    }
}
