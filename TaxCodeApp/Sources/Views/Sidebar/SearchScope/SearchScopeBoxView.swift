import SwiftUI
import TaxData

struct SearchScopeBoxView: View {
    @Binding var scope: SearchScope

    var body: some View {
        HStack(spacing: 8) {
            Text("Scope")
                .font(.caption)
                .foregroundStyle(.secondary)
            Picker("", selection: $scope) {
                ForEach(SearchScope.allCases) { item in
                    Text(item.rawValue).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}
