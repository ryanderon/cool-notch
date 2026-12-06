import Foundation
import OSLog

enum DropIntakeError: Error {
    case unreadableImage
}

/// Turns dropped or pasted content into file URLs. Files already on disk pass through untouched; an image,
/// a link or text is written into `folder` first; promised files are written there by the app that offers them.
struct DropIntake {
    let folder: DroppedFileFolder
    let reader: DroppedContentReader

    /// `deliver` runs with the files that are ready. Promised files arrive after the drop, so it can run
    /// later, and again if the source app writes more files than it announced. An empty array means the
    /// content could not be turned into a file.
    func collect(_ content: DroppedContent, deliver: @escaping ([URL]) -> Void) {
        switch content {
        case .files(let urls): deliver(urls)
        case .promisedFiles(let count): receivePromisedFiles(announcedCount: count, deliver: deliver)
        case .image, .link, .text: deliver(writtenFiles(for: content))
        }
    }

    private func writtenFiles(for content: DroppedContent) -> [URL] {
        do {
            guard let file = try droppedFile(for: content) else { return [] }
            return [try folder.write(file)]
        } catch {
            Logger.persistence.error("Could not save dropped content: \(String(describing: error), privacy: .public)")
            return []
        }
    }

    private func droppedFile(for content: DroppedContent) throws -> DroppedFile? {
        switch content {
        case .text(let text):
            return .text(text)
        case .link(let url, let title):
            return try .link(url, title: title)
        case .image(let source):
            guard let png = reader.pngImage() else { throw DropIntakeError.unreadableImage }
            return .image(png: png, source: source)
        case .files, .promisedFiles:
            return nil
        }
    }

    private func receivePromisedFiles(announcedCount: Int, deliver: @escaping ([URL]) -> Void) {
        let subfolder: URL
        do {
            subfolder = try folder.makeSubfolder()
        } catch {
            Logger.persistence.error("No folder for the drop: \(error.localizedDescription, privacy: .public)")
            deliver([])
            return
        }
        var batch = PromisedFileBatch(announcedCount: announcedCount)
        reader.receivePromisedFiles(into: subfolder) { fileURL in
            let ready = batch.record(fileURL)
            if !ready.isEmpty {
                deliver(ready)
            } else if batch.hasFailedCompletely {
                collectWithoutPromisedFiles(deliver: deliver)
            }
        }
    }

    /// A browser image is offered as a promised file and as plain image data. When the promise fails, the
    /// drag's pasteboard normally still holds the rest (it lasts until the next drag starts), so that is
    /// kept instead.
    private func collectWithoutPromisedFiles(deliver: @escaping ([URL]) -> Void) {
        guard let fallback = DroppedContent(reader.snapshot.withoutPromisedFiles) else {
            deliver([])
            return
        }
        collect(fallback, deliver: deliver)
    }
}
