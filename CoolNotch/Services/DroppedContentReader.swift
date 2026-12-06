import AppKit
import OSLog

/// Reads one pasteboard (a drag's, or the clipboard) into the plain values the drop rules work on.
/// Nothing here watches or polls: every read is the direct result of a drag or a paste.
struct DroppedContentReader {
    /// Everything the notch accepts: files, promised files, images, links and text.
    static let acceptedTypes: [NSPasteboard.PasteboardType] =
        [.fileURL, .URL, .png, .tiff, .string]
        + NSFilePromiseReceiver.readableDraggedTypes.map { NSPasteboard.PasteboardType($0) }

    /// Browsers put the page title next to a dragged link under this type.
    private static let linkTitleType = NSPasteboard.PasteboardType("public.url-name")

    enum Source {
        /// The pasteboard of a drag that is being dropped right now.
        case drag
        case clipboard
    }

    static var clipboard: DroppedContentReader { DroppedContentReader(pasteboard: .general, source: .clipboard) }

    let pasteboard: NSPasteboard
    let source: Source

    /// Cheap: image bytes are not read here, only whether an image is offered.
    var snapshot: PasteboardSnapshot {
        let urls = pasteboard.readObjects(forClasses: [NSURL.self]) as? [URL] ?? []
        let fileURLs = urls.filter(\.isFileURL)
        return PasteboardSnapshot(
            fileURLs: fileURLs,
            promisedFileCount: fileURLs.isEmpty ? promisedFileCount : 0,
            hasImage: pasteboard.availableType(from: [.png, .tiff]) != nil,
            link: urls.first { !$0.isFileURL },
            linkTitle: pasteboard.string(forType: Self.linkTitleType),
            text: pasteboard.string(forType: .string)
        )
    }

    /// The offered image as PNG, converting from TIFF when that is all the source app provides.
    func pngImage() -> Data? {
        if let png = pasteboard.data(forType: .png) { return png }
        guard let tiff = pasteboard.data(forType: .tiff) else { return nil }
        return NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
    }

    /// Asks the source app to write its promised files into `directory`. `fileDidArrive` runs on the main
    /// queue once per promised file, with nil for a file the app failed to write. The request ends by
    /// itself when the last file is written; nothing keeps running afterwards.
    /// AppKit only allows this while the drop is being performed, which is when the notch calls it.
    func receivePromisedFiles(into directory: URL, fileDidArrive: @escaping (URL?) -> Void) {
        for receiver in promiseReceivers {
            receiver.receivePromisedFiles(atDestination: directory, options: [:], operationQueue: .main) { url, error in
                MainActor.assumeIsolated {
                    if let error {
                        Logger.services.error("Promised file failed: \(error.localizedDescription, privacy: .public)")
                    }
                    fileDidArrive(error == nil ? url : nil)
                }
            }
        }
    }

    /// File promises can only be redeemed during a drop, so a clipboard never counts as carrying any.
    /// Some legacy promisers list no file type at all; each receiver still stands for at least one file.
    private var promisedFileCount: Int {
        guard source == .drag else { return 0 }
        return promiseReceivers.reduce(0) { $0 + max($1.fileTypes.count, 1) }
    }

    private var promiseReceivers: [NSFilePromiseReceiver] {
        pasteboard.readObjects(forClasses: [NSFilePromiseReceiver.self]) as? [NSFilePromiseReceiver] ?? []
    }
}
