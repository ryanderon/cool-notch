import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct DroppedContentTests {
    private let report = URL(filePath: "/Users/someone/Desktop/Report.pdf")
    private let page = URL(string: "https://www.example.com/articles/lofi")

    @Test func filesWinOverEverythingElseTheDragCarries() {
        let finderDrag = PasteboardSnapshot(fileURLs: [report], hasImage: true, text: "Report.pdf")

        #expect(DroppedContent(finderDrag) == .files([report]))
    }

    @Test func promisedFilesWinOverTheImageAndAddressSentAlongWithThem() {
        let browserImage = PasteboardSnapshot(promisedFileCount: 1, hasImage: true, link: page)

        #expect(DroppedContent(browserImage) == .promisedFiles(count: 1))
    }

    @Test func aFailedPromiseFallsBackToTheImage() {
        let browserImage = PasteboardSnapshot(promisedFileCount: 1, hasImage: true, link: page)

        #expect(DroppedContent(browserImage.withoutPromisedFiles) == .image(source: page))
    }

    @Test func rawImageKeepsItsAddressOnlyAsANameHint() {
        #expect(DroppedContent(PasteboardSnapshot(hasImage: true)) == .image(source: nil))
        #expect(DroppedContent(PasteboardSnapshot(hasImage: true, link: page)) == .image(source: page))
    }

    @Test func linkWinsOverItsOwnTextAndKeepsThePageTitle() throws {
        let address = try #require(page)
        let linkDrag = PasteboardSnapshot(link: address, linkTitle: "Lofi beats", text: address.absoluteString)

        #expect(DroppedContent(linkDrag) == .link(address, title: "Lofi beats"))
    }

    @Test func selectionThatIsOnlyAWebAddressBecomesALink() throws {
        let content = DroppedContent(PasteboardSnapshot(text: "  https://example.com/a?b=1\n"))

        #expect(content == .link(try #require(URL(string: "https://example.com/a?b=1")), title: nil))
    }

    @Test func ordinaryTextStaysText() {
        let sentence = "see https://example.com later"
        let fileTransfer = "ftp://example.com/file"

        #expect(DroppedContent(PasteboardSnapshot(text: sentence)) == .text(sentence))
        #expect(DroppedContent(PasteboardSnapshot(text: fileTransfer)) == .text(fileTransfer))
    }

    @Test func emptyPasteboardAndBlankTextAreNothing() {
        #expect(DroppedContent(PasteboardSnapshot()) == nil)
        #expect(DroppedContent(PasteboardSnapshot(text: " \n\t")) == nil)
    }

    @Test func summaryNamesWhatIsBeingDragged() {
        #expect(DroppedContent.files([report]).summary == "this file")
        #expect(DroppedContent.files([report, report]).summary == "2 files")
        #expect(DroppedContent.promisedFiles(count: 3).summary == "3 files")
        #expect(DroppedContent.image(source: nil).summary == "this image")
        #expect(DroppedContent.text("hello").summary == "this text")
    }

    @Test func airDropTakesEverythingButPlainText() throws {
        #expect(AirDropAvailability(.files([report])).isAvailable)
        #expect(AirDropAvailability(.promisedFiles(count: 2)).isAvailable)
        #expect(AirDropAvailability(.image(source: nil)).isAvailable)
        #expect(AirDropAvailability(.link(try #require(page), title: nil)).isAvailable)
        #expect(AirDropAvailability(.text("hello")) == .unavailable(reason: "Can't send text"))
    }
}

@MainActor
struct DroppedPromisedFileBatchTests {
    private let first = URL(filePath: "/tmp/drop/IMG_0001.heic")
    private let second = URL(filePath: "/tmp/drop/IMG_0002.heic")

    @Test func filesAreHeldBackUntilTheAnnouncedNumberHasReported() {
        var batch = PromisedFileBatch(announcedCount: 2)

        #expect(batch.record(first).isEmpty)
        #expect(batch.record(second) == [first, second])
        #expect(!batch.hasFailedCompletely)
    }

    @Test func aFailedFileDoesNotHoldBackTheOthers() {
        var batch = PromisedFileBatch(announcedCount: 2)

        #expect(batch.record(nil).isEmpty)
        #expect(batch.record(second) == [second])
        #expect(!batch.hasFailedCompletely)
    }

    @Test func extraFilesBeyondTheAnnouncedNumberArriveOneByOne() {
        var batch = PromisedFileBatch(announcedCount: 1)

        #expect(batch.record(first) == [first])
        #expect(batch.record(second) == [second])
    }

    @Test func failsCompletelyOnlyWhenEveryAnnouncedFileFailed() {
        var batch = PromisedFileBatch(announcedCount: 2)

        _ = batch.record(nil)
        #expect(!batch.hasFailedCompletely)
        _ = batch.record(nil)
        #expect(batch.hasFailedCompletely)
        // A stray extra failure must not trigger the fallback a second time.
        _ = batch.record(nil)
        #expect(!batch.hasFailedCompletely)
    }
}
