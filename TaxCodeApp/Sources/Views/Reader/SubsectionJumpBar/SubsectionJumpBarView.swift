//
//  SubsectionJumpBarView.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import SwiftUI

struct SubsectionJumpBarView: View {
    let anchors: [String]
    let highlightedAnchor: String?
    let onSelect: (String) -> Void

    var body: some View {
        if !anchors.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(anchors, id: \.self) { subVal in
                        SubsectionJumpPillView(
                            label: subVal,
                            isHighlighted: highlightedAnchor == subVal,
                            action: { onSelect(subVal) }
                        )
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 5)
            }
            .background(.bar)
            Divider()
        }
    }
}
