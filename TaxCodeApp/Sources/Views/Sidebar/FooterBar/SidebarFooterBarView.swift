import SwiftUI

struct SidebarFooterBarView: View {
    let totalSectionCount: Int
    let onOpenVolumeManager: () -> Void

    var body: some View {
        HStack {
            Text("\(totalSectionCount.formatted()) sections offline")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Button(action: onOpenVolumeManager) {
                Label("Volumes", systemImage: "books.vertical")
                    .font(.caption)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}
