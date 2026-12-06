import AVFoundation
import SwiftUI

/// What the mirror's disc is doing. The camera object itself lives beside this, so the phase can drive
/// animations without comparing capture sessions.
enum MirrorPhase: Equatable {
    case off
    case starting
    case live
    case accessDenied
    case noCamera
    case failed
}

/// A round mirror. The camera starts only when the user clicks the disc, never just because the nook
/// opened: starting a capture session takes a moment and would delay the open animation. Clicking again,
/// or closing the notch, turns it off and releases the session.
struct MirrorWidget: View {
    /// Keeps the disc's rim clear of the dividers on either side.
    private static let margin: CGFloat = 2

    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase = MirrorPhase.off
    @State private var camera: MirrorCamera?

    var body: some View {
        GeometryReader { proxy in
            let diameter = max(min(proxy.size.width, proxy.size.height) - 2 * Self.margin, 0)
            disc(diameter: diameter)
                .frame(width: diameter, height: diameter)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        // One spring per change of phase; it ends when the disc settles.
        .animation(reduceMotion ? .smooth(duration: 0.2) : .notchTab, value: phase)
        .onDisappear(perform: stopCamera)
    }

    private func disc(diameter: CGFloat) -> some View {
        ZStack {
            Circle().fill(theme.surface)
            if phase == .live, let camera {
                LiveMirror(session: camera.session, stop: stopCamera)
                    // The picture is an AppKit layer, which SwiftUI can fade but not scale.
                    .transition(.opacity)
            } else {
                Button(action: discClicked) {
                    MirrorPrompt(phase: phase, diameter: diameter)
                }
                .buttonStyle(NotchIconButtonStyle(size: diameter))
                // The mirror is a circle whatever "Prefer round buttons" says.
                .environment(\.notchButtonShape, .capsule)
                .accessibilityLabel(MirrorPrompt.accessibilityLabel(for: phase))
                .transition(reduceMotion ? .opacity : .scale(scale: 0.82).combined(with: .opacity))
            }
        }
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(theme.line, lineWidth: 0.5))
    }

    private func discClicked() {
        switch phase {
        case .off, .noCamera, .failed:
            phase = .starting
            Task { await startCamera() }
        case .accessDenied:
            phase = .off
            NSWorkspace.shared.openPrivacySettings(.camera)
        case .starting, .live:
            break
        }
    }

    private func startCamera() async {
        let starting = MirrorCamera()
        do {
            try await starting.start()
            // The notch may have closed while the camera was starting.
            guard phase == .starting else {
                starting.stop()
                return
            }
            camera = starting
            phase = .live
        } catch MirrorCameraError.accessDenied {
            phase = .accessDenied
        } catch MirrorCameraError.noCamera {
            phase = .noCamera
        } catch {
            phase = .failed
        }
    }

    /// The camera is released the moment it is no longer shown, never left running behind a closed notch.
    private func stopCamera() {
        camera?.stop()
        camera = nil
        phase = .off
    }
}

/// What the disc says while there is no picture: the name of the widget, or what went wrong and what a
/// click will do about it.
private struct MirrorPrompt: View {
    /// Below this the disc has room for the words but not for a glyph above them.
    private static let smallestDiameterWithGlyph: CGFloat = 90

    @Environment(\.lofi) private var theme
    let phase: MirrorPhase
    let diameter: CGFloat

    var body: some View {
        VStack(spacing: 3) {
            if actionTitle == nil || diameter >= Self.smallestDiameterWithGlyph {
                Image(systemName: systemImage)
                    .font(.system(size: min(max(diameter * 0.22, 16), 28), weight: .medium))
                    .padding(.bottom, 2)
            }
            Text(message)
                .font(LofiFont.label(diameter < Self.smallestDiameterWithGlyph ? 10 : 12))
                .multilineTextAlignment(.center)
                .lineLimit(2)
            if let actionTitle {
                Text(actionTitle)
                    .font(LofiFont.label(diameter < Self.smallestDiameterWithGlyph ? 10 : 11, weight: .semibold))
                    .foregroundStyle(theme.accent)
                    .lineLimit(1)
            }
        }
        .foregroundStyle(theme.muted)
        .minimumScaleFactor(0.75)
        // A circle is narrowest where the first and last lines sit, so the text keeps well inside it.
        .frame(width: diameter * 0.74)
    }

    static func accessibilityLabel(for phase: MirrorPhase) -> String {
        switch phase {
        case .off, .live: "Mirror"
        case .starting: "Mirror, starting the camera"
        case .accessDenied: "Mirror, camera access is off. Open Settings"
        case .noCamera: "Mirror, no camera found. Try again"
        case .failed: "Mirror, the camera did not start. Try again"
        }
    }

    private var systemImage: String {
        switch phase {
        case .off, .starting, .live: "web.camera"
        case .accessDenied: "lock.fill"
        case .noCamera: "video.slash.fill"
        case .failed: "exclamationmark.triangle.fill"
        }
    }

    private var message: String {
        switch phase {
        case .off, .live: "Mirror"
        case .starting: "Starting..."
        case .accessDenied: "Camera access is off"
        case .noCamera: "No camera found"
        case .failed: "Camera did not start"
        }
    }

    private var actionTitle: String? {
        switch phase {
        case .off, .starting, .live: nil
        case .accessDenied: "Open Settings"
        case .noCamera, .failed: "Try Again"
        }
    }
}

/// The running camera. A tap gesture rather than a Button: the picture is an AppKit view, and a Button
/// would not receive clicks that land on it.
private struct LiveMirror: View {
    let session: AVCaptureSession
    let stop: () -> Void

    var body: some View {
        CameraPreview(session: session)
            .allowsHitTesting(false)
            .contentShape(Circle())
            .onTapGesture(perform: stop)
            .help("Turn the mirror off")
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Mirror")
            .accessibilityValue("On")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, stop)
    }
}

private struct CameraPreview: NSViewRepresentable {
    let session: AVCaptureSession

    func makeNSView(context: Context) -> RoundCameraView {
        RoundCameraView(session: session)
    }

    func updateNSView(_ nsView: RoundCameraView, context: Context) {}
}

/// Rounds the preview on its own layer as well as through SwiftUI's clip shape. The picture is a
/// layer-hosting AppKit view, and the layer's own corner mask is the one that holds while it fades.
private final class RoundCameraView: NSView {
    init(session: AVCaptureSession) {
        super.init(frame: .zero)
        let previewLayer = AVCaptureVideoPreviewLayer(session: session)
        previewLayer.videoGravity = .resizeAspectFill
        previewLayer.connection?.automaticallyAdjustsVideoMirroring = false
        previewLayer.connection?.isVideoMirrored = true
        previewLayer.masksToBounds = true
        layer = previewLayer
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        return nil
    }

    override func layout() {
        super.layout()
        layer?.cornerRadius = min(bounds.width, bounds.height) / 2
    }
}
