import AudioToolbox
import Foundation
import Testing
@testable import FineTune

@MainActor
struct InputReconnectTests {
    private let fallback = AudioDevice(id: 90001, uid: "builtin", name: "Mic", icon: nil, supportsAutoEQ: false)
    private let preferred = AudioDevice(id: 90002, uid: "bt", name: "DJI", icon: nil, supportsAutoEQ: false)
    private let devices = MockAudioDeviceMonitor()
    private let settings = SettingsManager(directory: FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString))
    private let volume: MockDeviceVolumeProviding
    private let engine: AudioEngine

    init() {
        volume = MockDeviceVolumeProviding(deviceMonitor: devices)
        engine = AudioEngine(permission: AudioRecordingPermission(), settingsManager: settings,
                             autoEQProfileManager: AutoEQProfileManager(), deviceProvider: devices,
                             processMonitor: StubProcessMonitor(), deviceVolumeMonitor: volume,
                             isAlive: { _ in true }, startMonitorsAutomatically: false)
        devices.inputDevices = [fallback]
        settings.setPreferredInputDeviceUID(preferred.uid)
        settings.setLockedInputDeviceUID(fallback.uid)
        volume.defaultInputDeviceUID = fallback.uid
        volume.liveInputID = fallback.id
    }

    private func connect() {
        devices.inputDevices.append(preferred)
        devices.onInputDeviceConnected?(preferred.uid, preferred.name)
    }

    private func notify(_ device: AudioDevice) {
        volume.defaultInputDeviceUID = device.uid
        engine.handleDefaultInputDeviceChanged(device.uid)
    }

    @Test func defaultNotificationBeforeEnumeration() {
        volume.liveInputID = preferred.id
        notify(preferred)
        connect()
        if volume.liveInputID == fallback.id { notify(fallback) }
        #expect(settings.lockedInputDeviceUID == preferred.uid)
        #expect(volume.liveInputID == preferred.id)
        #expect(!volume.inputWrites.contains(fallback.id))
    }

    @Test func staleCacheDoesNotHideFallbackWrite() {
        volume.defaultInputDeviceUID = preferred.uid
        connect()
        #expect(volume.inputWrites == [preferred.id])
    }

    @Test func enumerationBeforeDefaultNotification() {
        connect()
        notify(preferred)
        #expect(volume.inputWrites == [preferred.id])
    }

    @Test func disabledLockLeavesDefaultAlone() {
        settings.appSettings.lockInputDevice = false
        connect()
        #expect(volume.inputWrites.isEmpty)
        #expect(settings.lockedInputDeviceUID == fallback.uid)
    }

    @Test func explicitSelectionSupersedesPreference() {
        engine.setLockedInputDevice(fallback)
        connect()
        #expect(settings.preferredInputDeviceUID == fallback.uid)
        #expect(volume.inputWrites == [fallback.id])
    }

    @Test func launchWithPreferredAlreadyPresent() {
        devices.inputDevices.append(preferred)
        engine.start()
        defer { engine.stop() }
        #expect(settings.lockedInputDeviceUID == preferred.uid)
        #expect(volume.inputWrites == [preferred.id])
    }

    @Test func duplicateConnectDoesNotWriteTwice() {
        connect()
        devices.onInputDeviceConnected?(preferred.uid, preferred.name)
        #expect(volume.inputWrites == [preferred.id])
    }

    @Test func fallbackWhenPreferredDisconnects() {
        connect()
        notify(preferred)
        devices.inputDevices = [fallback]
        devices.onInputDeviceDisconnected?(preferred.uid, preferred.name)
        #expect(volume.liveInputID == fallback.id)
        #expect(settings.lockedInputDeviceUID == fallback.uid)
        #expect(settings.preferredInputDeviceUID == preferred.uid)
        notify(fallback)
        connect()
        #expect(volume.inputWrites == [preferred.id, fallback.id, preferred.id])
    }

    @Test func unavailableHALDoesNotRewriteCachedTarget() {
        volume.liveInputID = nil
        volume.defaultInputDeviceUID = preferred.uid
        connect()
        #expect(volume.inputWrites.isEmpty)
    }

    @Test(arguments: [true, false])
    func lateFallbackEchoAfterReconnect(fallbackStillActive: Bool) {
        connect()
        notify(preferred)
        devices.inputDevices = [fallback]
        devices.onInputDeviceDisconnected?(preferred.uid, preferred.name)
        // Reconnect before the notification for the fallback write arrives.
        volume.liveInputID = preferred.id
        connect()
        if fallbackStillActive { volume.liveInputID = fallback.id }
        notify(fallback)
        #expect(volume.liveInputID == preferred.id)
        #expect(volume.inputWrites.count == (fallbackStillActive ? 3 : 2))
    }
}
