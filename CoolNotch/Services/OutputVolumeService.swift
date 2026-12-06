import AudioToolbox
import CoreAudio
import Foundation
import OSLog

/// What the default output device is set to. `level` runs from 0 to 1.
struct OutputVolume: Equatable {
    let level: Double
    let isMuted: Bool
}

/// Wraps CoreAudio property listeners: the system calls back when the volume or mute of the default output
/// device changes, or when another device becomes the default. Nothing polls, and no permission is needed.
/// Only runs while the Volume live activity is enabled.
/// Stop point: `stop()` removes every listener.
final class OutputVolumeService {
    /// Called with every reading, the first one included, so the receiver decides what is news.
    var volumeDidChange: ((OutputVolume) -> Void)?
    /// Called before the first reading of a newly chosen device, whose volume is not a change of the old one's.
    var deviceDidChange: (() -> Void)?

    private var isRunning = false
    private var device: AudioOutputDevice?
    /// The addresses `device` is being listened on; a display or HDMI output may have neither.
    private var watchedAddresses: [AudioObjectPropertyAddress] = []

    // CoreAudio removes a listener by the identity of its block, so each is created once and kept.
    private lazy var deviceListener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
        MainActor.assumeIsolated { self?.followDefaultDevice() }
    }
    private lazy var volumeListener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
        MainActor.assumeIsolated { self?.publishCurrentVolume() }
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        var address = AudioOutputDevice.defaultDeviceAddress
        let status = AudioObjectAddPropertyListenerBlock(AudioOutputDevice.systemObject, &address, .main, deviceListener)
        if status != noErr {
            Logger.services.error("Could not listen for the default output device: \(status, privacy: .public)")
        }
        followDefaultDevice()
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        var address = AudioOutputDevice.defaultDeviceAddress
        AudioObjectRemovePropertyListenerBlock(AudioOutputDevice.systemObject, &address, .main, deviceListener)
        unwatchDevice()
    }

    /// Moves the volume and mute listeners to whichever device is the default now.
    private func followDefaultDevice() {
        unwatchDevice()
        guard isRunning, let current = AudioOutputDevice.current else { return }
        device = current
        for var address in [AudioOutputDevice.volumeAddress, AudioOutputDevice.muteAddress] where current.has(address) {
            if AudioObjectAddPropertyListenerBlock(current.id, &address, .main, volumeListener) == noErr {
                watchedAddresses.append(address)
            }
        }
        deviceDidChange?()
        publishCurrentVolume()
    }

    private func unwatchDevice() {
        guard let device else { return }
        for var address in watchedAddresses {
            AudioObjectRemovePropertyListenerBlock(device.id, &address, .main, volumeListener)
        }
        watchedAddresses = []
        self.device = nil
    }

    private func publishCurrentVolume() {
        guard let device, let level = device.volume else { return }
        volumeDidChange?(OutputVolume(level: level, isMuted: device.isMuted == true))
    }
}
