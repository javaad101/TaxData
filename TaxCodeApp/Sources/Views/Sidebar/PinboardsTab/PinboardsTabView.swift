import SwiftUI
import TaxData

struct PinboardsTabView: View {
    @Binding var document: TaxWorkflowDocument
    let corpus: CorpusController
    let refreshToken: Int
    let onOpenNote: (String) -> Void
    let onOpenRoute: (ProvisionRoute) -> Void

    var body: some View {
        let _ = refreshToken
        let annotated = corpus.database.allAnnotatedSections()
        let bookmarks = corpus.database.bookmarks()

        Group {
            if annotated.isEmpty && bookmarks.isEmpty && document.pinnedProvisions.isEmpty {
                VStack {
                    Spacer(minLength: 0)
                    ContentUnavailableView(
                        "No Notes or Pins Yet",
                        systemImage: "note.text",
                        description: Text("Add a note or pin any Code or Regulation section to find it here and in Spotlight.")
                    )
                    .padding(.horizontal, 12)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    if !annotated.isEmpty {
                        Section("Notes (\(annotated.count))") {
                            ForEach(annotated) { entry in
                                Button {
                                    onOpenNote(entry.summary.id)
                                } label: {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(entry.summary.displayTitle)
                                            .font(.subheadline.weight(.semibold))
                                        Text(entry.note.trimmingCharacters(in: .whitespacesAndNewlines))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(2)
                                    }
                                    .padding(.vertical, 2)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if !document.pinnedProvisions.isEmpty || !bookmarks.isEmpty {
                        Section("Pinned") {
                            ForEach(document.pinnedProvisions) { pin in
                                let title = corpus.title(forSectionID: pin.route.sectionID)
                                Button {
                                    onOpenRoute(pin.route)
                                } label: {
                                    HStack(spacing: 4) {
                                        Text(title)
                                            .font(.subheadline)
                                            .lineLimit(1)
                                        if let anchor = pin.route.anchor {
                                            Text("(\(anchor.replacingOccurrences(of: "/", with: ")(")))")
                                                .font(.caption.monospaced())
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button("Remove Pin", role: .destructive) {
                                        document.togglePin(pin.route)
                                    }
                                }
                            }
                        }
                    }
                }
                .listStyle(.sidebar)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
