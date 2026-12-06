import Foundation

extension AppModel {
    /// The teleprompter raises no events of its own: it is shown from the nook header and hidden from its
    /// own close button, both through the coordinator.
    func connectTeleprompterEvents() {}

    /// Nothing runs between sessions: the script loads on first use and every animation and countdown
    /// belongs to the panel's view, so there is no module to turn on or off.
    func teleprompterLifecycleObservations() -> [Task<Void, Never>] {
        []
    }
}
