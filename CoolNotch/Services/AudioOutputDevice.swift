import AudioToolbox
import CoreAudio
import Foundation

nonisolated enum AudioOutputError: Error, Equatable {
    /// The device has no such control (an HDMI or display output has no volume of its own).
    case noSuchControl
    case rejected(status: OSStatus)
}

/// One CoreAudio output device, and the two properties of it the notch reads and sets. Public API only.
struct AudioOutputDevice: Equatable {
    static let systemObject = AudioObjectID(kAudioObjectSystemObject)
    static let defaultDeviceAddress = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultOutputDevice,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )
    /// The volume the system slider shows. `VirtualMainVolume` is the current name; only its older
    /// `VirtualMasterVolume` alias is deprecated.
    static let volumeAddress = AudioObjectPropertyAddress(
        mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
        mScope: kAudioObjectPropertyScopeOutput,
        mElement: kAudioObjectPropertyElementMain
    )
    static let muteAddress = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyMute,
        mScope: kAudioObjectPropertyScopeOutput,
        mElement: kAudioObjectPropertyElementMain
    )

    let id: AudioObjectID

    /// The device sound is playing through now; nil when there is none.
    static var current: AudioOutputDevice? {
        guard let id: AudioObjectID = value(of: defaultDeviceAddress, on: systemObject),
              id != kAudioObjectUnknown else { return nil }
        return AudioOutputDevice(id: id)
    }

    /// 0 to 1; nil for a device without a volume control.
    var volume: Double? {
        let level: Float32? = Self.value(of: Self.volumeAddress, on: id)
        return level.map { Double(min(max($0, 0), 1)) }
    }

    /// Nil for a device that cannot be muted.
    var isMuted: Bool? {
        let flag: UInt32? = Self.value(of: Self.muteAddress, on: id)
        return flag.map { $0 == 1 }
    }

    func has(_ address: AudioObjectPropertyAddress) -> Bool {
        var address = address
        return AudioObjectHasProperty(id, &address)
    }

    func setVolume(_ level: Double) throws(AudioOutputError) {
        try Self.setValue(Float32(min(max(level, 0), 1)), of: Self.volumeAddress, on: id)
    }

    func setMuted(_ isMuted: Bool) throws(AudioOutputError) {
        try Self.setValue(UInt32(isMuted ? 1 : 0), of: Self.muteAddress, on: id)
    }

    /// Nil when the object has no such property or the read fails.
    private static func value<Value>(of address: AudioObjectPropertyAddress, on object: AudioObjectID) -> Value? {
        var address = address
        guard AudioObjectHasProperty(object, &address) else { return nil }
        var size = UInt32(MemoryLayout<Value>.size)
        let storage = UnsafeMutablePointer<Value>.allocate(capacity: 1)
        defer { storage.deallocate() }
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, storage) == noErr else { return nil }
        return storage.pointee
    }

    private static func setValue<Value>(
        _ value: Value,
        of address: AudioObjectPropertyAddress,
        on object: AudioObjectID
    ) throws(AudioOutputError) {
        var address = address
        var isSettable: DarwinBoolean = false
        guard AudioObjectHasProperty(object, &address),
              AudioObjectIsPropertySettable(object, &address, &isSettable) == noErr, isSettable.boolValue else {
            throw .noSuchControl
        }
        var value = value
        let status = AudioObjectSetPropertyData(object, &address, 0, nil, UInt32(MemoryLayout<Value>.size), &value)
        guard status == noErr else { throw .rejected(status: status) }
    }
}
