import SwiftUI
import TaxData

struct RelatedRegPillView: View {
    let reg: SectionSummary
    let action: () -> Void

    var body: some View {
        Button("§ \(reg.number)", action: action)
            .buttonStyle(.bordered)
            .controlSize(.mini)
            .help(reg.heading)
    }
}
