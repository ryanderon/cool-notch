import Observation

/// Why the last drop, paste, or send did nothing. Shown in the tray until the next one succeeds.
enum TrayNotice: Equatable {
    case nothingToPaste
    case contentNotKept
    case airDropUnavailable

    var message: String {
        switch self {
        case .nothingToPaste: "Nothing to paste. Copy a file, image, link or text first."
        case .contentNotKept: "That couldn't be saved. Drag it again."
        case .airDropUnavailable: "AirDrop can't send this now. Check Wi-Fi and Bluetooth."
        }
    }
}

/// What the Drop Area and the Tray show about a drag in progress. It only changes on drag events
/// (enter, crossing from one tile to the other, exit), never per pointer move.
@Observable
final class DropSession {
    /// What the drag over the notch carries; nil outside a drag.
    private(set) var draggedContent: DroppedContent?
    private(set) var target = DropTarget.tray
    var notice: TrayNotice?

    func begin(with content: DroppedContent) {
        draggedContent = content
        target = .tray
    }

    func retarget(_ newTarget: DropTarget) {
        guard newTarget != target else { return }
        target = newTarget
    }

    func end() {
        draggedContent = nil
        target = .tray
    }
}
