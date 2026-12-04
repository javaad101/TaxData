//
//  ProvisionListRowView.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import SwiftUI
import TaxData

struct ProvisionListRowView: View {
    let item: ProvisionListItem

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.primaryHeading)
                        .font(.headline)
                        .lineLimit(1)

                    if !item.subheading.isEmpty {
                        Text(item.subheading)
                            .font(.subheadline)
                            .foregroundStyle(.primary.opacity(0.85))
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 8)

                Text(item.sectionReference)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            if let snippet = item.snippet, !snippet.isEmpty {
                Text(Self.renderHighlightedSnippet(snippet))
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            } else {
                Text(item.cleanPreview)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.leading, 6)
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    private static func renderHighlightedSnippet(_ rawSnippet: String) -> AttributedString {
        var result = AttributedString()
        var remainder = rawSnippet[...]
        while let openIdx = remainder.firstIndex(of: "«") {
            let before = String(remainder[..<openIdx])
            if !before.isEmpty {
                result.append(AttributedString(before))
            }
            let afterOpen = remainder.index(after: openIdx)
            if let closeIdx = remainder[afterOpen...].firstIndex(of: "»") {
                var highlighted = AttributedString(String(remainder[afterOpen..<closeIdx]))
                highlighted.backgroundColor = Color.yellow.opacity(0.32)
                highlighted.foregroundColor = .primary
                highlighted.inlinePresentationIntent = .stronglyEmphasized
                result.append(highlighted)
                remainder = remainder[remainder.index(after: closeIdx)...]
            } else {
                result.append(AttributedString(String(remainder[openIdx...])))
                return result
            }
        }
        if !remainder.isEmpty {
            result.append(AttributedString(String(remainder)))
        }
        return result
    }
}
