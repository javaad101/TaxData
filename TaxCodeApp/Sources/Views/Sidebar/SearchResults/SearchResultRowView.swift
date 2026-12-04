import SwiftUI
import TaxData

struct SearchResultRowView: View {
    let hit: SearchHit
    let onOpen: () -> Void
    let onOpenNewTab: () -> Void
    let onOpenInSplitPane: () -> Void
    let onPopOut: () -> Void

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(hit.summary.displayTitle)
                        .font(.subheadline.weight(.semibold))
                    if let anchor = hit.targetAnchor {
                        Text("(\(anchor.replacingOccurrences(of: "/", with: ")(")))")
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 4)
                }
                if !hit.summary.heading.isEmpty {
                    Text(hit.summary.heading)
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                }
                Text(Self.renderSnippet(hit.snippet))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Open", action: onOpen)
            Button("Open in New Tab", action: onOpenNewTab)
            Button("Open in Split View", action: onOpenInSplitPane)
            Button("Open in Separate Window", action: onPopOut)
        }
    }

    private static func renderSnippet(_ rawSnippet: String) -> AttributedString {
        var result = AttributedString()
        var remainder = rawSnippet[...]
        while let openIdx = remainder.firstIndex(of: "«") {
            let before = String(remainder[..<openIdx])
            if !before.isEmpty {
                result.append(AttributedString(before))
            }
            let afterOpen = remainder.index(after: openIdx)
            if let closeIdx = remainder[afterOpen...].firstIndex(of: "»") {
                var boldPart = AttributedString(String(remainder[afterOpen..<closeIdx]))
                boldPart.inlinePresentationIntent = .stronglyEmphasized
                boldPart.foregroundColor = .primary
                result.append(boldPart)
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
