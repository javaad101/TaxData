import SwiftUI
import TaxData

struct MailSidebarView: View {
    let corpus: CorpusController
    @Binding var selection: SidebarSelection
    let refreshToken: Int
    let onDeleteFolder: (String) -> Void

    var body: some View {
        let _ = refreshToken
        let folders = corpus.database.userFolders()
        let counts = corpus.database.folderSectionCounts()

        List(selection: Binding<SidebarSelection?>(
            get: { selection },
            set: { if let newValue = $0 { selection = newValue } }
        )) {
            HStack {
                Text("All")
                Spacer(minLength: 4)
                if corpus.totalSectionCount > 0 {
                    Text("\(corpus.totalSectionCount)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
            .tag(SidebarSelection.all)

            Section("Folders") {
                ForEach(folders) { folder in
                    let count = counts[folder.id] ?? 0
                    HStack {
                        Label(folder.name, systemImage: "folder")
                        Spacer(minLength: 4)
                        if count > 0 {
                            Text("\(count)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }
                    .tag(SidebarSelection.folder(folder.id))
                    .contextMenu {
                        Button("Delete Folder", role: .destructive) {
                            onDeleteFolder(folder.id)
                        }
                    }
                }
            }
        }
        .listStyle(.sidebar)
    }
}
