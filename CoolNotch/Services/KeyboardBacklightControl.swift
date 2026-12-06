import Foundation
import ObjectiveC

/// The backlight of the built-in keyboard.
///
/// macOS has no public call for this either. `KeyboardBrightnessClient` is a class of the private
/// CoreBrightness framework, so it is looked up by name at run time and every selector is checked before
/// use; anything missing makes the control unavailable and the keys stay with macOS. Checked on macOS
/// 27.2: the class and its three selectors exist with the signatures used here, and the read returns the level.
final class KeyboardBacklightControl: LevelControl {
    private typealias IDsReader = @convention(c) (AnyObject, Selector) -> Unmanaged<NSArray>?
    private typealias Reader = @convention(c) (AnyObject, Selector, UInt64) -> Float
    private typealias Writer = @convention(c) (AnyObject, Selector, Float, UInt64) -> Bool

    private static let frameworkPath = "/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness"
    private static let idsSelector = NSSelectorFromString("copyKeyboardBacklightIDs")
    private static let readSelector = NSSelectorFromString("brightnessForKeyboard:")
    private static let writeSelector = NSSelectorFromString("setBrightness:forKeyboard:")

    /// Nil when the class or one of its selectors is gone.
    private let client: NSObject?

    init() {
        dlopen(Self.frameworkPath, RTLD_LAZY)
        let candidate = (objc_getClass("KeyboardBrightnessClient") as? NSObject.Type)?.init()
        let selectors = [Self.idsSelector, Self.readSelector, Self.writeSelector]
        client = candidate.flatMap { client in selectors.allSatisfy(client.responds(to:)) ? client : nil }
    }

    var level: Double? {
        guard let client, let keyboard else { return nil }
        // The cast gives the method's address the C signature its type encoding (`f24@0:8Q16`) describes.
        let read = unsafeBitCast(client.method(for: Self.readSelector), to: Reader.self)
        return Double(min(max(read(client, Self.readSelector, keyboard), 0), 1))
    }

    func setLevel(_ level: Double) throws(LevelControlError) {
        guard let client, let keyboard else { throw .unavailable }
        // As above, for `B28@0:8f16Q20`.
        let write = unsafeBitCast(client.method(for: Self.writeSelector), to: Writer.self)
        guard write(client, Self.writeSelector, Float(min(max(level, 0), 1)), keyboard) else { throw .rejected }
    }

    /// The first keyboard with a backlight; nil on a Mac without one (a desktop, a clamshell with a plain keyboard).
    private var keyboard: UInt64? {
        guard let client else { return nil }
        let read = unsafeBitCast(client.method(for: Self.idsSelector), to: IDsReader.self)
        let ids = read(client, Self.idsSelector)?.takeRetainedValue() as? [NSNumber]
        return ids?.first?.uint64Value
    }
}
