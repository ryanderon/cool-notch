import AppKit
import PDFKit
import UniformTypeIdentifiers

enum DocumentTextError: Error, Equatable {
    case unsupportedType
    case noText
}

/// Pulls plain text out of a file for the assistant: text, Markdown, source code, RTF, Word, HTML, and PDF.
/// Only the beginning of long documents is read, since the model can't take more.
enum DocumentTextReader {
    static func canRead(_ url: URL) -> Bool {
        guard let type = UTType(filenameExtension: url.pathExtension) else { return false }
        return [UTType.text, .pdf, .rtf, .html].contains { type.conforms(to: $0) }
            || ["doc", "docx", "md", "markdown"].contains(url.pathExtension.lowercased())
    }

    /// Reads off the main thread; PDFs and Word files can take a moment.
    static func text(of url: URL, limit: Int) async throws -> String {
        try await Task.detached(priority: .userInitiated) {
            let text = try readText(of: url)
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { throw DocumentTextError.noText }
            return String(trimmed.prefix(limit))
        }.value
    }

    private nonisolated static func readText(of url: URL) throws -> String {
        let type = UTType(filenameExtension: url.pathExtension)
        if type?.conforms(to: .pdf) == true {
            guard let document = PDFDocument(url: url) else { throw DocumentTextError.noText }
            return document.string ?? ""
        }
        if type?.conforms(to: .plainText) == true || ["md", "markdown"].contains(url.pathExtension.lowercased()) {
            return try String(contentsOf: url, encoding: .utf8)
        }
        guard canReadAttributed(type: type, url: url) else { throw DocumentTextError.unsupportedType }
        return try NSAttributedString(url: url, options: [:], documentAttributes: nil).string
    }

    private nonisolated static func canReadAttributed(type: UTType?, url: URL) -> Bool {
        guard let type else { return false }
        return type.conforms(to: .rtf) || type.conforms(to: .html) || type.conforms(to: .text)
            || ["doc", "docx"].contains(url.pathExtension.lowercased())
    }
}
