import SwiftUI
import TaxData

struct ProvisionListRowView: View {
    let item: ProvisionListItem

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(primaryHeading)
                        .font(.headline)
                        .lineLimit(1)

                    if !subheading.isEmpty {
                        Text(subheading)
                            .font(.subheadline)
                            .foregroundStyle(.primary.opacity(0.85))
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 8)

                Text(sectionReference)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Text(bodyPreview)
                .font(.body)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(.leading, 6)
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    private var primaryHeading: String {
        let heading = item.summary.heading.trimmingCharacters(in: .whitespacesAndNewlines)
        return heading.isEmpty ? item.summary.displayTitle : heading
    }

    private var subheading: String {
        let parts = item.summary.breadcrumb
            .components(separatedBy: " › ")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return parts.last ?? (item.summary.corpus == .irc ? "Internal Revenue Code" : "Treasury Regulations")
    }

    private var sectionReference: String {
        let base = "§ \(item.summary.number)"
        if let anchor = item.targetAnchor, !anchor.isEmpty {
            return "\(base)(\(anchor.replacingOccurrences(of: "/", with: ")(")))"
        }
        return base
    }

    private var bodyPreview: AttributedString {
        if let snippet = item.snippet, !snippet.isEmpty {
            return Self.renderHighlightedSnippet(snippet)
        }
        let clean = item.summary.previewText
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return AttributedString(clean)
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
