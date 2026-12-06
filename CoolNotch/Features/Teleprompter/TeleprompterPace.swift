import CoreGraphics
import Foundation

/// Reading speed in words per minute: the unit speakers already think in (relaxed speech is about 130
/// to 160), and one that keeps its meaning when the font size changes.
enum TeleprompterPace {
    static let range = 60...300
    static let step = 10
    static let standard = 140

    static func clamped(_ wordsPerMinute: Int) -> Int {
        min(max(wordsPerMinute, range.lowerBound), range.upperBound)
    }

    static func faster(than wordsPerMinute: Int) -> Int {
        clamped(wordsPerMinute + step)
    }

    static func slower(than wordsPerMinute: Int) -> Int {
        clamped(wordsPerMinute - step)
    }

    /// Seconds a reader needs for the whole script at this pace.
    static func readingTime(wordCount: Int, wordsPerMinute: Int) -> TimeInterval {
        TimeInterval(max(wordCount, 0)) / TimeInterval(clamped(wordsPerMinute)) * 60
    }
}

/// How far and how fast the laid-out text travels. Computed once per layout, so a whole read-through is
/// one animation rather than a position updated every frame.
struct TeleprompterScrollPlan: Equatable {
    /// Points from the first line in the focus band to the last line in it.
    let distance: CGFloat
    /// Seconds from the top of the script to its end.
    let readingTime: TimeInterval

    init(distance: CGFloat, wordCount: Int, wordsPerMinute: Int) {
        self.distance = max(distance, 0)
        readingTime = TeleprompterPace.readingTime(wordCount: wordCount, wordsPerMinute: wordsPerMinute)
    }

    var pointsPerSecond: CGFloat {
        readingTime > 0 ? distance / readingTime : 0
    }

    /// `progress` is 0 at the top and 1 at the end.
    func offset(at progress: Double) -> CGFloat {
        distance * Self.clamped(progress)
    }

    func progress(atOffset offset: CGFloat) -> Double {
        distance > 0 ? Self.clamped(offset / distance) : 0
    }

    /// Seconds left when the reader is already `progress` of the way through.
    func duration(from progress: Double) -> TimeInterval {
        readingTime * (1 - Self.clamped(progress))
    }

    private static func clamped(_ progress: Double) -> Double {
        min(max(progress, 0), 1)
    }
}
