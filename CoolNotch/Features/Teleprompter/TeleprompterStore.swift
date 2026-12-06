import Foundation
import Observation

/// The script and how far the reader is into it. The script is stored as JSON in Application Support.
@Observable
final class TeleprompterStore {
    private(set) var script: TeleprompterScript

    /// Lives here rather than in the view so the reader is still on the same line after the nook or the
    /// drop area covered the script for a moment.
    var phase = TeleprompterPhase.ready

    /// 0 at the top, 1 with the last line in the focus band. The scrolling layer writes it whenever it
    /// stops; it is not observed because no view draws from it.
    @ObservationIgnored var readingProgress = 0.0

    @ObservationIgnored private let document: LocalDocument<TeleprompterScript>

    init(document: LocalDocument<TeleprompterScript>) {
        self.document = document
        script = document.load(default: TeleprompterScript())
    }

    /// A different text makes the old position meaningless, so the session starts over.
    func replaceScript(_ newScript: TeleprompterScript) {
        guard newScript != script else { return }
        script = newScript
        rewind()
        document.scheduleSave(newScript)
    }

    func rewind() {
        phase = .ready
        readingProgress = 0
    }

    func flushPendingSave() {
        document.flush()
    }
}
