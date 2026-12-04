import SwiftUI

struct SidebarTabBarView: View {
    @Binding var activeTab: SidebarTab

    var body: some View {
        HStack(spacing: 4) {
            ForEach(SidebarTab.allCases) { tab in
                SidebarTabButtonView(
                    tab: tab,
                    isSelected: activeTab == tab,
                    action: { activeTab = tab }
                )
            }
        }
        .padding(3)
        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
        .padding(.horizontal, 12)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }
}
