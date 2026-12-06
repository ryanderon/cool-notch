import Foundation

/// The few facts about a drag or the clipboard that decide what CoolNotch does with it. A plain value, so the
/// rules below are tested without a real pasteboard.
struct PasteboardSnapshot: Equatable {
    var fileURLs: [URL] = []
    /// Files an app offers to write on drop (Photos, Mail attachments, images dragged out of a browser).
    var promisedFileCount = 0
    var hasImage = false
    var link: URL?
    /// The page title browsers send along with a dragged link.
    var linkTitle: String?
    var text: String?

    /// Used when a promised file never arrives: whatever else the drag carried is kept instead.
    var withoutPromisedFiles: PasteboardSnapshot {
        var copy = self
        copy.promisedFileCount = 0
        return copy
    }
}

/// What a drop or a paste turns into.
enum DroppedContent: Equatable {
    /// Already on disk. The tray only references these; CoolNotch never copies, moves, or deletes them.
    case files([URL])
    case promisedFiles(count: Int)
    /// `source` is where a browser image came from; it only helps to name the file.
    case image(source: URL?)
    case link(URL, title: String?)
    case text(String)

    /// Most specific first. A Finder drag also carries the file's name as text and its icon as an image, and
    /// a browser image also carries its address, so the order decides what the user meant.
    init?(_ snapshot: PasteboardSnapshot) {
        if !snapshot.fileURLs.isEmpty {
            self = .files(snapshot.fileURLs)
        } else if snapshot.promisedFileCount > 0 {
            self = .promisedFiles(count: snapshot.promisedFileCount)
        } else if snapshot.hasImage {
            self = .image(source: snapshot.link)
        } else if let link = snapshot.link ?? Self.webAddress(in: snapshot.text) {
            self = .link(link, title: snapshot.linkTitle)
        } else if let text = snapshot.text, text.contains(where: { !$0.isWhitespace }) {
            self = .text(text)
        } else {
            return nil
        }
    }

    /// "2 files", "this link": how the drop area names what is being dragged.
    var summary: String {
        switch self {
        case .files(let urls): Self.fileSummary(count: urls.count)
        case .promisedFiles(let count): Self.fileSummary(count: count)
        case .image: "this image"
        case .link: "this link"
        case .text: "this text"
        }
    }

    private static func fileSummary(count: Int) -> String {
        count == 1 ? "this file" : "\(count) files"
    }

    /// A selection that is nothing but a web address is kept as a link, not as a text file.
    private static func webAddress(in text: String?) -> URL? {
        let words = text?.split(whereSeparator: \.isWhitespace) ?? []
        guard words.count == 1, let url = URL(string: String(words[0])), let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme), url.host() != nil else { return nil }
        return url
    }
}

/// Whether the AirDrop tile can take what is being dragged. AirDrop sends files, images and links; macOS
/// refuses plain text, so the tile says so instead of accepting a drop that would go nowhere.
enum AirDropAvailability: Equatable {
    case available
    case unavailable(reason: String)

    init(_ content: DroppedContent) {
        switch content {
        case .files, .promisedFiles, .image, .link: self = .available
        case .text: self = .unavailable(reason: "Can't send text")
        }
    }

    var isAvailable: Bool { self == .available }
}

/// Promised files arrive one callback at a time, with no signal that the last one is in. The batch holds
/// them back until the announced number has reported, so one drop becomes one tray group (or one AirDrop
/// sheet). Apps that write more files than they announced deliver the extras one by one afterwards.
struct PromisedFileBatch: Equatable {
    private(set) var awaited: Int
    private var received: [URL] = []
    private(set) var deliveredCount = 0

    init(announcedCount: Int) {
        awaited = announcedCount
    }

    /// True at the moment the last announced file has reported and none of them arrived.
    var hasFailedCompletely: Bool { awaited == 0 && deliveredCount == 0 }

    /// Records one callback (`nil` for a file that failed) and returns the files ready to hand on.
    mutating func record(_ fileURL: URL?) -> [URL] {
        awaited -= 1
        if let fileURL {
            received.append(fileURL)
        }
        guard awaited <= 0 else { return [] }
        let ready = received
        received = []
        deliveredCount += ready.count
        return ready
    }
}
