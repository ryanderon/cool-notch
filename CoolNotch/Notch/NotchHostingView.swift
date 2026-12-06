import AppKit
import SwiftUI

/// Hosts the SwiftUI notch and turns AppKit input (hover, drags, trackpad scrolls) into events.
/// Everything is scoped to the visible notch shape: there is no global monitor, and no work while
/// the cursor is elsewhere.
final class NotchHostingView: NSHostingView<NotchRootView> {
    var interactiveSize: CGSize = .zero {
        didSet {
            guard interactiveSize != oldValue else { return }
            updateTrackingAreas()
        }
    }

    /// The shape's middle relative to the view's middle; not zero when the live-activity wings are uneven.
    var interactiveOffset: CGFloat = 0 {
        didSet {
            guard interactiveOffset != oldValue else { return }
            updateTrackingAreas()
        }
    }

    var pointerDidEnter: (() -> Void)?
    var pointerDidExit: (() -> Void)?
    /// A drag from another app reached the notch shape; the content is what it carries.
    var dragDidEnter: ((DroppedContent) -> Void)?
    /// The drag's position, measured from the top-left corner of the notch shape.
    var dragDidMove: ((CGPoint) -> Void)?
    var dragDidExit: (() -> Void)?
    /// The drag was released on the notch. The reader gives access to its pasteboard; promised files can
    /// only be requested before this callback returns.
    var contentDropped: ((DroppedContentReader) -> Void)?
    var scrollDidOccur: ((NSEvent) -> Void)?

    private var notchTrackingArea: NSTrackingArea?
    private var isPointerInside = false
    /// Read once when a drag enters the panel and kept until it leaves, so moving the drag reads nothing.
    private var draggedContent: DroppedContent?
    private var isDragInside = false

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        registerForDraggedTypes(DroppedContentReader.acceptedTypes)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let notchTrackingArea {
            removeTrackingArea(notchTrackingArea)
        }
        let trackingArea = NSTrackingArea(
            rect: interactiveRect,
            options: [.mouseEnteredAndExited, .activeAlways],
            owner: self
        )
        addTrackingArea(trackingArea)
        notchTrackingArea = trackingArea
        reconcilePointer()
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        setPointerInside(true)
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        setPointerInside(false)
    }

    /// The interactive area changes size under a pointer that is not moving (the panel opens, the tab bar
    /// appears or goes). AppKit sends no enter or exit for an area that was replaced, so without this the
    /// hover state would be stuck, or even inverted, until the pointer crossed the edge again.
    private func reconcilePointer() {
        guard let window else { return }
        let location = convert(window.mouseLocationOutsideOfEventStream, from: nil)
        setPointerInside(interactiveRect.contains(location))
    }

    private func setPointerInside(_ isInside: Bool) {
        guard isInside != isPointerInside else { return }
        isPointerInside = isInside
        if isInside {
            pointerDidEnter?()
        } else {
            pointerDidExit?()
        }
    }

    override func scrollWheel(with event: NSEvent) {
        super.scrollWheel(with: event)
        scrollDidOccur?(event)
    }

    // The panel is non-activating, so the first click must reach SwiftUI directly.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    // MARK: Drags

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        let operation = super.draggingEntered(sender)
        // Drags that start inside CoolNotch (an item dragged out of the Tray) have a local source and are ignored,
        // and so is a drag the notch could not take as a copy: the drop area never opens for those.
        if sender.draggingSource == nil, !copyOperation(offeredBy: sender).isEmpty {
            draggedContent = DroppedContent(dragReader(for: sender).snapshot)
        }
        updateDrag(sender)
        return isDragInside ? copyOperation(offeredBy: sender) : operation
    }

    override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        let operation = super.draggingUpdated(sender)
        updateDrag(sender)
        return isDragInside ? copyOperation(offeredBy: sender) : operation
    }

    /// Without this AppKit keeps calling `draggingUpdated` while the drag hovers motionless.
    override func wantsPeriodicDraggingUpdates() -> Bool {
        false
    }

    override func draggingExited(_ sender: (any NSDraggingInfo)?) {
        super.draggingExited(sender)
        endDrag()
    }

    override func concludeDragOperation(_ sender: (any NSDraggingInfo)?) {
        super.concludeDragOperation(sender)
        endDrag()
    }

    /// A release anywhere on the notch shape is accepted; the model decides between the Tray and AirDrop
    /// from where the drag was last seen.
    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        if super.performDragOperation(sender) { return true }
        guard isDragInside else { return false }
        contentDropped?(dragReader(for: sender))
        return true
    }

    private func dragReader(for info: any NSDraggingInfo) -> DroppedContentReader {
        DroppedContentReader(pasteboard: info.draggingPasteboard, source: .drag)
    }

    /// A rejected or cancelled drop gets neither `concludeDragOperation` nor `draggingExited`; without this
    /// the drop area would stay open after the drag is over.
    override func draggingEnded(_ sender: any NSDraggingInfo) {
        super.draggingEnded(sender)
        endDrag()
    }

    /// The panel is larger than the visible shape, so a drag only counts once it reaches the shape itself.
    private func updateDrag(_ info: any NSDraggingInfo) {
        guard let draggedContent else { return }
        let location = convert(info.draggingLocation, from: nil)
        let isInside = interactiveRect.contains(location)
        if isInside != isDragInside {
            isDragInside = isInside
            if isInside {
                dragDidEnter?(draggedContent)
            } else {
                dragDidExit?()
            }
        }
        if isInside {
            dragDidMove?(shapePoint(for: location))
        }
    }

    /// The notch only ever takes a copy. A source that offers nothing but a move would delete its original
    /// after the drop, so that drag is refused instead.
    private func copyOperation(offeredBy info: any NSDraggingInfo) -> NSDragOperation {
        let offered = info.draggingSourceOperationMask
        return [NSDragOperation.copy, .generic, .link].first { offered.contains($0) } ?? []
    }

    private func endDrag() {
        draggedContent = nil
        guard isDragInside else { return }
        isDragInside = false
        dragDidExit?()
    }

    private func shapePoint(for location: CGPoint) -> CGPoint {
        let rect = interactiveRect
        return CGPoint(x: location.x - rect.minX, y: isFlipped ? location.y - rect.minY : rect.maxY - location.y)
    }

    private var interactiveRect: CGRect {
        let originY = isFlipped ? 0 : bounds.height - interactiveSize.height
        return CGRect(
            x: (bounds.width - interactiveSize.width) / 2 + interactiveOffset,
            y: originY,
            width: interactiveSize.width,
            height: interactiveSize.height
        )
    }
}
