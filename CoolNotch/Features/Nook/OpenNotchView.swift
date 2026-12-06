import SwiftUI

/// The open panel: a bar row level with the physical notch, then the selected tab. The tabs themselves
/// live in `NotchTabBar`, floating under the panel.
/// Everything in here only exists while the notch is open, so closing releases it.
struct OpenNotchView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let tab: NookTab
    let layout: NotchLayout

    var body: some View {
        VStack(spacing: layout.contentPadding) {
            HeaderCompanions()
                .frame(maxWidth: .infinity, alignment: .trailing)
                .frame(height: layout.barHeight)
                .padding(.horizontal, layout.contentPadding + 6)
            ZStack {
                NookTabContent(tab: tab)
                    .id(tab)
                    .transition(reduceMotion ? .opacity : .notchTabContent)
            }
            .frame(height: NotchLayout.contentHeight)
            .padding(.horizontal, layout.contentPadding)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .animation(reduceMotion ? .smooth(duration: 0.2) : .notchTab, value: tab)
    }
}

private struct NookTabContent: View {
    let tab: NookTab

    var body: some View {
        switch tab {
        case .nook: NookGridView()
        case .music: MusicTabView()
        case .calendar: CalendarWidget()
        case .tray: TrayView()
        case .claude: ClaudeTabView()
        }
    }
}
