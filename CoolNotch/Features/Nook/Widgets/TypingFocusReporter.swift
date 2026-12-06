import SwiftUI

extension View {
    /// Tells the coordinator when a text field in the notch starts or stops editing, which drives the
    /// "don't close while typing" and "lock while typing" settings.
    func reportsTyping(_ isFocused: Bool, to coordinator: ActivityCoordinator) -> some View {
        onChange(of: isFocused) { _, focused in
            if focused {
                coordinator.typingBegan()
            } else {
                coordinator.typingEnded()
            }
        }
    }

    /// Keeps the nook open while this view is on screen (a game, a chat), even if the pointer leaves.
    func holdsNookOpen(_ coordinator: ActivityCoordinator) -> some View {
        onAppear(perform: coordinator.interactionBegan)
            .onDisappear(perform: coordinator.interactionEnded)
    }
}
