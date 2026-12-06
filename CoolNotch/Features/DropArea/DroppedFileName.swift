import Foundation

/// A file CoolNotch writes for content that was not a file yet (an image, a link, a text selection).
struct DroppedFile: Equatable {
    let name: String
    let contents: Data

    static func text(_ text: String) -> DroppedFile {
        DroppedFile(name: DroppedFileName.text(text), contents: Data(text.utf8))
    }

    static func image(png: Data, source: URL?) -> DroppedFile {
        DroppedFile(name: DroppedFileName.image(source: source), contents: png)
    }

    /// A `.webloc` is a property list with one key, which Finder and every browser open as a link.
    static func link(_ url: URL, title: String?) throws -> DroppedFile {
        let contents = try PropertyListSerialization.data(
            fromPropertyList: ["URL": url.absoluteString], format: .xml, options: 0
        )
        return DroppedFile(name: DroppedFileName.link(url, title: title), contents: contents)
    }

    /// The address inside a `.webloc`. AirDrop sends that instead of the file, because an iPhone opens a
    /// link but has nothing that opens this file format.
    static func linkAddress(inWebloc contents: Data) throws -> URL? {
        let propertyList = try PropertyListSerialization.propertyList(from: contents, format: nil)
        let address = (propertyList as? [String: Any])?["URL"] as? String
        return address.flatMap { URL(string: $0) }
    }
}

/// Names for those files, derived from the content so the tray reads like the things that were dropped.
enum DroppedFileName {
    /// Long enough to recognize a sentence or a page title, short enough for a tray tile.
    static let maximumStemLength = 40

    static func text(_ text: String) -> String {
        let firstLine = text.split(whereSeparator: \.isNewline).first { $0.contains { !$0.isWhitespace } }
        return stem(from: String(firstLine ?? ""), fallback: "Text") + ".txt"
    }

    static func link(_ url: URL, title: String?) -> String {
        let host = url.host().map { $0.hasPrefix("www.") ? String($0.dropFirst(4)) : $0 }
        return stem(from: title ?? host ?? "", fallback: "Link") + ".webloc"
    }

    static func image(source: URL?) -> String {
        let sourceName = source?.deletingPathExtension().lastPathComponent ?? ""
        return stem(from: sourceName == "/" ? "" : sourceName, fallback: "Image") + ".png"
    }

    /// Removes what a file name can't hold (path separators, line breaks, a leading dot that would hide
    /// the file) and cuts it to a readable length.
    static func stem(from raw: String, fallback: String) -> String {
        let cleaned = raw
            .map { character -> Character in
                if character == "/" || character == ":" { return "-" }
                return character.isNewline || character.unicodeScalars.contains(where: isControl) ? " " : character
            }
        let collapsed = String(cleaned).split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
        let visible = String(collapsed.drop { $0 == "." || $0 == " " })
        let shortened = visible.prefix(maximumStemLength)
        // The cut can land right after a space; a file name must not end in one.
        guard let lastVisible = shortened.lastIndex(where: { $0 != " " }) else { return fallback }
        return String(shortened[...lastVisible])
    }

    /// "Note.txt" becomes "Note 2.txt" when the folder already has one. Compared without case, as the
    /// default macOS file system does.
    static func unique(_ name: String, among takenNames: Set<String>) -> String {
        let taken = Set(takenNames.map { $0.lowercased() })
        guard taken.contains(name.lowercased()) else { return name }
        let stem = (name as NSString).deletingPathExtension
        let pathExtension = (name as NSString).pathExtension
        let suffix = pathExtension.isEmpty ? "" : ".\(pathExtension)"
        var number = 2
        while taken.contains("\(stem) \(number)\(suffix)".lowercased()) {
            number += 1
        }
        return "\(stem) \(number)\(suffix)"
    }

    private static func isControl(_ scalar: Unicode.Scalar) -> Bool {
        scalar.properties.generalCategory == .control
    }
}
