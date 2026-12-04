import SwiftUI
import TaxData

struct BrowseTabView: View {
    @Binding var browseScope: CitationTarget.CorpusKind
    let ircGroups: [HierarchyGroup]
    let cfrGroups: [HierarchyGroup]
    let onOpenRoute: (ProvisionRoute) -> Void

    var body: some View {
        let groups = browseScope == .irc ? ircGroups : cfrGroups

        VStack(spacing: 0) {
            Picker("", selection: $browseScope) {
                Text("IRC (26 U.S.C.)").tag(CitationTarget.CorpusKind.irc)
                Text("Regs (26 C.F.R.)").tag(CitationTarget.CorpusKind.cfr)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 12)
            .padding(.bottom, 8)

            Divider()

            List {
                ForEach(groups) { group in
                    Section {
                        ForEach(group.sections) { sec in
                            Button {
                                onOpenRoute(ProvisionRoute(sectionID: sec.id))
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(sec.displayTitle)
                                        .font(.caption.weight(.semibold))
                                    if !sec.heading.isEmpty {
                                        Text(sec.heading)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    } header: {
                        Text(group.breadcrumb)
                            .font(.caption.weight(.semibold))
                    }
                }
            }
            .listStyle(.sidebar)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
