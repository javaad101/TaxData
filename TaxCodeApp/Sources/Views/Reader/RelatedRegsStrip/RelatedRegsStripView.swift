//
//  RelatedRegsStripView.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import SwiftUI
import TaxData

struct RelatedRegsStripView: View {
    let summary: SectionSummary
    let relatedRegs: [SectionSummary]
    let parentIRC: SectionSummary?
    let onOpenRelated: (ProvisionRoute) -> Void

    var body: some View {
        if summary.corpus == .irc && !relatedRegs.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(relatedRegs) { reg in
                        RelatedRegPillView(reg: reg) {
                            onOpenRelated(ProvisionRoute(sectionID: reg.id))
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
            }
            .background(.bar)
            Divider()
        } else if let parentIRC {
            HStack(spacing: 8) {
                Button("\(parentIRC.displayTitle) — \(parentIRC.heading)") {
                    onOpenRelated(ProvisionRoute(sectionID: parentIRC.id))
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .background(.bar)
            Divider()
        }
    }
}
