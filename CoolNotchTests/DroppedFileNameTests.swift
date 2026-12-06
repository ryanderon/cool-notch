import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct DroppedFileNameTests {
    @Test func textIsNamedAfterItsFirstNonEmptyLine() {
        #expect(DroppedFileName.text("\n\n  Call the plumber  \nbefore noon") == "Call the plumber.txt")
        #expect(DroppedFileName.text(" \n ") == "Text.txt")
    }

    @Test func longTextIsCutToAReadableLength() {
        let name = DroppedFileName.text(String(repeating: "word ", count: 30))

        #expect(name.hasSuffix(".txt"))
        #expect(name.count <= DroppedFileName.maximumStemLength + 4)
        #expect(!name.dropLast(4).hasSuffix(" "))
    }

    @Test func charactersAFileNameCannotHoldAreReplaced() {
        #expect(DroppedFileName.text("a/b: c\td") == "a-b- c d.txt")
        #expect(DroppedFileName.text(".hidden note") == "hidden note.txt")
        #expect(DroppedFileName.text(". note") == "note.txt")
        #expect(DroppedFileName.text("...") == "Text.txt")
    }

    @Test func linkPrefersThePageTitleThenTheHost() throws {
        let page = try #require(URL(string: "https://www.example.com/articles/lofi"))
        let mail = try #require(URL(string: "mailto:someone@example.com"))

        #expect(DroppedFileName.link(page, title: "Lofi beats: a guide") == "Lofi beats- a guide.webloc")
        #expect(DroppedFileName.link(page, title: nil) == "example.com.webloc")
        #expect(DroppedFileName.link(mail, title: nil) == "Link.webloc")
    }

    @Test func imageBorrowsTheNameOfTheFileItCameFrom() throws {
        let photo = try #require(URL(string: "https://example.com/photos/cat.jpg?size=large"))
        let site = try #require(URL(string: "https://example.com/"))

        #expect(DroppedFileName.image(source: photo) == "cat.png")
        #expect(DroppedFileName.image(source: site) == "Image.png")
        #expect(DroppedFileName.image(source: nil) == "Image.png")
    }

    @Test func takenNamesGetTheNextFreeNumber() {
        #expect(DroppedFileName.unique("Note.txt", among: []) == "Note.txt")
        #expect(DroppedFileName.unique("Note.txt", among: ["Note.txt"]) == "Note 2.txt")
        #expect(DroppedFileName.unique("Note.txt", among: ["Note.txt", "Note 2.txt"]) == "Note 3.txt")
        #expect(DroppedFileName.unique("example.com.webloc", among: ["example.com.webloc"]) == "example.com 2.webloc")
        #expect(DroppedFileName.unique("README", among: ["README"]) == "README 2")
    }

    @Test func collisionsIgnoreCaseLikeTheFileSystem() {
        #expect(DroppedFileName.unique("note.txt", among: ["NOTE.TXT"]) == "note 2.txt")
    }

    @Test func linkFileRoundTripsItsAddress() throws {
        let page = try #require(URL(string: "https://example.com/a?b=1&c=2"))
        let file = try DroppedFile.link(page, title: "Example")

        #expect(file.name == "Example.webloc")
        #expect(try DroppedFile.linkAddress(inWebloc: file.contents) == page)
    }

    @Test func textFileHoldsTheTextAsUTF8() {
        let file = DroppedFile.text("café\nsecond line")

        #expect(file.name == "café.txt")
        #expect(String(data: file.contents, encoding: .utf8) == "café\nsecond line")
    }
}

@MainActor
struct DroppedFileFolderTests {
    private let folder = DroppedFileFolder(
        directory: FileManager.default.temporaryDirectory
            .appending(path: "CoolNotchTests-drops-\(UUID().uuidString)", directoryHint: .isDirectory)
    )

    @Test func sameNameTwiceIsWrittenAsTwoFiles() throws {
        let first = try folder.write(.text("Shopping list"))
        let second = try folder.write(.text("Shopping list"))

        #expect(first.lastPathComponent == "Shopping list.txt")
        #expect(second.lastPathComponent == "Shopping list 2.txt")
        #expect(try String(contentsOf: second, encoding: .utf8) == "Shopping list")
        try folder.deleteEverything()
    }

    @Test func ownsOnlyWhatIsInsideIt() throws {
        let written = try folder.write(.text("mine"))
        let sibling = folder.directory.deletingLastPathComponent().appending(path: "elsewhere.txt")

        #expect(folder.owns(written))
        #expect(!folder.owns(sibling))
        #expect(!folder.owns(folder.directory))
        try folder.deleteEverything()
    }

    @Test func deletingTheLastPromisedFileRemovesItsSubfolder() throws {
        let subfolder = try folder.makeSubfolder()
        let promised = subfolder.appending(path: "IMG_0001.heic")
        try Data([1, 2, 3]).write(to: promised)

        try folder.delete(promised)

        #expect(!FileManager.default.fileExists(atPath: subfolder.path(percentEncoded: false)))
        #expect(FileManager.default.fileExists(atPath: folder.directory.path(percentEncoded: false)))
        try folder.deleteEverything()
    }

    @Test func neverDeletesAFileOutsideTheFolder() throws {
        let outside = FileManager.default.temporaryDirectory
            .appending(path: "CoolNotchTests-keep-\(UUID().uuidString).txt")
        try Data("keep me".utf8).write(to: outside)

        try folder.delete(outside)

        #expect(FileManager.default.fileExists(atPath: outside.path(percentEncoded: false)))
        try FileManager.default.removeItem(at: outside)
    }
}
