import Foundation

/// The short strings the Pulse widget shows. Numbers follow the user's locale for the decimal separator.
enum PulseFormat {
    private static let rateUnits = ["B/s", "KB/s", "MB/s", "GB/s"]
    /// Memory is counted in powers of 1024, which is how macOS labels RAM (a "16 GB" Mac has 16 x 1024^3 bytes).
    private static let bytesPerGigabyte = 1_073_741_824.0

    /// "37%" from a 0...1 share.
    static func percent(_ share: Double) -> String {
        "\(Int((min(max(share, 0), 1) * 100).rounded()))%"
    }

    /// "512 B/s", "1.2 MB/s", "48 MB/s": at most three digits, in decimal units like the rest of macOS.
    static func byteRate(_ bytesPerSecond: Double, locale: Locale = .current) -> String {
        var value = max(bytesPerSecond, 0)
        var unitIndex = 0
        // 999.5 would round to "1000", so it moves up a unit first and reads "1.0" there.
        while value >= 999.5 && unitIndex < rateUnits.count - 1 {
            value /= 1000
            unitIndex += 1
        }
        // One decimal only where it carries information: below 10 of a unit, and never for single bytes.
        let fractionLength = unitIndex > 0 && value < 9.95 ? 1 : 0
        return "\(number(value, fractionLength: fractionLength, locale: locale)) \(rateUnits[unitIndex])"
    }

    /// "11.2 / 16 GB". The total drops its decimal when the Mac has a whole number of gigabytes.
    static func memory(_ usage: MemoryUsage, locale: Locale = .current) -> String {
        let used = Double(usage.usedBytes) / bytesPerGigabyte
        let total = Double(usage.totalBytes) / bytesPerGigabyte
        let totalFractionLength = total == total.rounded() ? 0 : 1
        return "\(number(used, fractionLength: 1, locale: locale))"
            + " / \(number(total, fractionLength: totalFractionLength, locale: locale)) GB"
    }

    /// "82%", "82% charging", or "82% plugged in" when the charger is connected but the battery is held.
    static func battery(_ snapshot: PowerSourceSnapshot) -> String {
        if snapshot.isCharging {
            return "\(snapshot.level)% charging"
        }
        return snapshot.isOnACPower ? "\(snapshot.level)% plugged in" : "\(snapshot.level)%"
    }

    private static func number(_ value: Double, fractionLength: Int, locale: Locale) -> String {
        value.formatted(.number.precision(.fractionLength(fractionLength)).grouping(.never).locale(locale))
    }
}
