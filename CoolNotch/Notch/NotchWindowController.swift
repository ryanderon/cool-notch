import AppKit
import SwiftUI

/// Owns the single notch panel for the app's lifetime; it is repositioned and shown or hidden, never recreated.
final class NotchWindowController {
    /// Everything the AppKit side needs from the model, observed as one value.
    private struct FrameState: Equatable {
        let panelFrame: CGRect?
        let interactiveSize: CGSize
        /// How far the shape's middle sits to the right of the notch's middle (uneven live-activity wings).
        let interactiveOffset: CGFloat
        let isOpen: Bool

        init(model: AppModel) {
            let presentation = model.coordinator.presentation
            isOpen = presentation.isOpen
            guard let placement = model.placement, let layout = model.layout, !model.appRuleEffect.hidesNotch else {
                panelFrame = nil
                interactiveSize = .zero
                interactiveOffset = 0
                return
            }
            panelFrame = placement.geometry.panelFrame(fitting: layout.panelSize)
            interactiveOffset = layout.horizontalOffset(for: presentation)
            interactiveSize = layout.interactiveSize(
                for: presentation,
                isHovering: model.coordinator.isPointerInside,
                trackTitleWidth: model.trackTitleWidth
            )
        }
    }

    private let model: AppModel
    private let panel = NotchPanel()
    private let hostingView: NotchHostingView
    private var lastState: FrameState?

    /// Lives as long as the controller; wakes only when the presentation, hover, or layout changes.
    private var stateObservation: Task<Void, Never>?
    private var occlusionToken: NSObjectProtocol?
    /// Both exist only while the nook is open: a click in another app, or switching apps, closes it.
    private var outsideClickMonitor: Any?
    private var appSwitchToken: NSObjectProtocol?
    private var resignKeyToken: NSObjectProtocol?

    init(model: AppModel) {
        self.model = model
        hostingView = NotchHostingView(rootView: NotchRootView(model: model))
        // The panel has a fixed size that fits every presentation. Without this, the hosting view recomputes
        // the window's min/max size from the content on every animation frame, forcing extra layout passes.
        hostingView.sizingOptions = []
        panel.contentView = hostingView
        connectInput()
        observeOcclusion()
        observeState()
    }

    private func observeState() {
        stateObservation = Task { [weak self, model] in
            for await state in Observations({ FrameState(model: model) }) {
                self?.apply(state)
            }
        }
    }

    private func apply(_ state: FrameState) {
        defer { lastState = state }
        guard let panelFrame = state.panelFrame else {
            panel.orderOut(nil)
            return
        }
        if panel.frame != panelFrame {
            panel.setFrame(panelFrame, display: true)
        }
        if !panel.isVisible {
            panel.orderFrontRegardless()
        }
        hostingView.interactiveOffset = state.interactiveOffset
        hostingView.interactiveSize = state.interactiveSize
        if lastState?.isOpen != state.isOpen {
            updateOutsideClickMonitor(isOpen: state.isOpen)
        }
        if let lastState, lastState.isOpen != state.isOpen {
            performHapticFeedback()
            if !state.isOpen {
                returnKeyboardFocus()
            }
        }
    }

    /// Global monitors only see events sent to other apps, so clicks inside the notch never reach it; clicks on
    /// the panel's transparent margin fall through to the app below and do. Mouse-down monitoring needs no
    /// Accessibility permission.
    private func updateOutsideClickMonitor(isOpen: Bool) {
        if isOpen {
            guard outsideClickMonitor == nil else { return }
            let coordinator = model.coordinator
            outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { _ in
                MainActor.assumeIsolated { coordinator.clickedOutside() }
            }
            appSwitchToken = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
            ) { notification in
                let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                // Opening CoolNotch's own Settings activates this app; that isn't leaving the notch.
                guard app?.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
                MainActor.assumeIsolated { coordinator.switchedToAnotherApp() }
            }
        } else {
            if let outsideClickMonitor {
                NSEvent.removeMonitor(outsideClickMonitor)
            }
            if let appSwitchToken {
                NSWorkspace.shared.notificationCenter.removeObserver(appSwitchToken)
            }
            outsideClickMonitor = nil
            appSwitchToken = nil
        }
    }

    /// The panel only becomes key for Notes/To-dos typing; once the notch closes, keystrokes must go back
    /// to the app the user was in. That app never stopped being active, so re-activating it restores focus.
    private func returnKeyboardFocus() {
        guard panel.isKeyWindow else { return }
        panel.makeFirstResponder(nil)
        NSWorkspace.shared.frontmostApplication?.activate()
    }

    private func performHapticFeedback() {
        guard !model.settings.general.disableHaptics else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
    }

    private func connectInput() {
        let coordinator = model.coordinator
        let swipeInput = TrackpadSwipeInput(model: model)
        hostingView.pointerDidEnter = { coordinator.pointerEntered() }
        hostingView.pointerDidExit = { coordinator.pointerExited() }
        let eyeTracker = model.eyeTracker
        hostingView.dragDidEnter = { [model] content in
            model.dragEntered(carrying: content)
            eyeTracker.play(.surprised)
        }
        hostingView.dragDidMove = { [model] point in model.dragMoved(to: point) }
        hostingView.dragDidExit = { [model] in model.dragEnded() }
        hostingView.contentDropped = { [model] reader in model.acceptDrop(from: reader) }
        hostingView.scrollDidOccur = { swipeInput.handle($0) }
    }

    private func observeOcclusion() {
        occlusionToken = NotificationCenter.default.addObserver(
            forName: NSWindow.didChangeOcclusionStateNotification, object: panel, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.model.isPanelVisible = self.panel.occlusionState.contains(.visible)
            }
        }
        // Clicking into another app ends typing even though no text field reported losing focus.
        resignKeyToken = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: panel, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let coordinator = self?.model.coordinator, coordinator.isTyping else { return }
                coordinator.typingEnded()
            }
        }
    }
}
