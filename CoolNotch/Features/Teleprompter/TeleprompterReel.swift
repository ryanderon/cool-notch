import SwiftUI

/// Hosts the Core Animation script inside the SwiftUI panel. SwiftUI only hands over a new state when a
/// setting, the script, or the phase changes; the scrolling itself never passes through here.
struct TeleprompterReel: NSViewRepresentable {
    let state: TeleprompterReelState
    let store: TeleprompterStore

    func makeNSView(context: Context) -> TeleprompterReelView {
        let view = TeleprompterReelView(progress: store.readingProgress)
        view.progressDidSettle = { [store] in store.readingProgress = $0 }
        view.didReachEnd = { [store] in
            // The reader may have paused in the very frame the last line arrived.
            if store.phase == .scrolling {
                store.phase = .finished
            }
        }
        return view
    }

    func updateNSView(_ view: TeleprompterReelView, context: Context) {
        view.apply(state)
    }

    static func dismantleNSView(_ view: TeleprompterReelView, coordinator: ()) {
        view.settle()
    }
}
