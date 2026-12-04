//
//  BackForwardGlassPillView.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import SwiftUI

struct BackForwardGlassPillView: View {
    let canGoBack: Bool
    let canGoForward: Bool
    let onGoBack: () -> Void
    let onGoForward: () -> Void

    var body: some View {
        GlassEffectContainer {
            HStack(spacing: 0) {
                Button(action: onGoBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 28, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!canGoBack)
                .opacity(canGoBack ? 1.0 : 0.35)
                .help("Back (⌘[)")

                Divider()
                    .frame(height: 14)
                    .opacity(0.35)

                Button(action: onGoForward) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 28, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!canGoForward)
                .opacity(canGoForward ? 1.0 : 0.35)
                .help("Forward (⌘])")
            }
            .glassEffect(.regular.interactive(), in: .capsule)
        }
    }
}
