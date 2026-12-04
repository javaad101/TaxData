import SwiftUI
import TaxData

struct HistoryTabView: View {
    let database: TaxDatabase
    let refreshToken: Int
    let onOpenRoute: (ProvisionRoute) -> Void

    var body: some View {
        let _ = refreshToken
        let entries = database.recentHistory(limit: 100)

        Group {
            if entries.isEmpty {
                VStack {
                    Spacer(minLength: 0)
                    ContentUnavailableView(
                        "No Recent History",
                        systemImage: "clock",
                        description: Text("Sections you open will appear here.")
                    )
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(entries) { entry in
                        Button {
                            onOpenRoute(ProvisionRoute(sectionID: entry.summary.id, anchor: entry.anchor))
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.summary.displayTitle)
                                    .font(.subheadline.weight(.semibold))
                                if !entry.summary.heading.isEmpty {
                                    Text(entry.summary.heading)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .listStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
