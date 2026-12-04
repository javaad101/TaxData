//
//  ReaderTabStripView.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import SwiftUI

struct ReaderTabStripView: View {
    @Binding var document: TaxWorkflowDocument
    let onPopOutRoute: (ProvisionRoute) -> Void
    let onToggleSplitPane: () -> Void

    var body: some View {
        HStack(spacing: 8) {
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

            Spacer()

            SplitPaneToggleButtonView(
                isSplitOpen: document.splitPane != nil,
                action: onToggleSplitPane
            )
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.bar)
    }
}
