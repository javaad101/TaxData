//
//  SplitPaneToggleButtonView.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import SwiftUI

struct SplitPaneToggleButtonView: View {
    let isSplitOpen: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isSplitOpen ? "rectangle.split.2x1.fill" : "rectangle.split.2x1")
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .help("Toggle Split View (⇧⌘D)")
    }
}
