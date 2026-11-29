import CoreAudio
import Foundation

/// Sends Spotify's audio to a Bluetooth speaker and keeps every other sound on the Mac.
///
/// How it works:
/// 1. A Core Audio process tap captures Spotify's audio and mutes it on the normal output.
/// 2. A private aggregate device pairs that tap with the Bluetooth speaker.
/// 3. An IO callback copies the tapped audio to the speaker.
/// 4. While on, the Mac's default output is kept off the Bluetooth speaker, so other apps stay local.
final class AudioRouter {
    enum Status: Equatable {
        case off
        case waitingForSpeaker
        case waitingForSpotify(speaker: String)
        case active(speaker: String)
        case failed(String)
    }

    var onChange: ((Status) -> Void)?
    private(set) var status: Status = .off { didSet { if status != oldValue { onChange?(status) } } }

    var isEnabled: Bool {
        get { UserDefaults.standard.object(forKey: "enabled") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "enabled"); reconcile() }
    }

    /// The speaker the user picked. nil means "first connected Bluetooth speaker".
    var preferredSpeakerUID: String? {
        get { UserDefaults.standard.string(forKey: "speakerUID") }
        set { UserDefaults.standard.set(newValue, forKey: "speakerUID"); reconcile() }
    }

    // Live routing state.
    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateID = AudioObjectID(kAudioObjectUnknown)
    private var ioProcID: AudioDeviceIOProcID?
    private var routeKey: String?
    /// The Bluetooth speaker we moved the Mac's default output away from, to restore when turned off.
    private var displacedDefaultUID: String?
    private var listenersInstalled = false

    func start() {
        installListeners()
        reconcile()
    }

    func stop() {
        teardown()
        restoreDefaultOutput()
    }

    func bluetoothSpeakers() -> [OutputDevice] {
        OutputDevice.all().filter(\.isBluetooth)
    }

    var currentSpeakerUID: String? { targetSpeaker()?.uid }

    // MARK: - Reconcile

    /// Brings the routing in line with the current settings, devices, and running processes.
    func reconcile() {
        guard isEnabled else {
            teardown()
            restoreDefaultOutput()
            status = .off
            return
        }
        guard let speaker = targetSpeaker() else {
            teardown()
            status = .waitingForSpeaker
            return
        }
        keepDefaultOutputOff(speaker)

        let processes = SpotifyProcesses.objects()
        guard !processes.isEmpty else {
            teardown()
            status = .waitingForSpotify(speaker: speaker.name)
            return
        }

        let key = speaker.uid + "|" + processes.sorted().map(String.init).joined(separator: ",")
        if key == routeKey, aggregateID != kAudioObjectUnknown {
            status = .active(speaker: speaker.name)
            return
        }

        teardown()
        do {
            try build(processes: processes, speaker: speaker)
            routeKey = key
            status = .active(speaker: speaker.name)
        } catch {
            teardown()
            status = .failed(error.localizedDescription)
        }
    }

    private func targetSpeaker() -> OutputDevice? {
        let speakers = bluetoothSpeakers()
        if let uid = preferredSpeakerUID, let match = speakers.first(where: { $0.uid == uid }) { return match }
        return speakers.first
    }

    // MARK: - Default output guard

    private func macOutput() -> OutputDevice? {
        let devices = OutputDevice.all()
        return devices.first(where: \.isBuiltIn)
            ?? devices.first(where: { !$0.isBluetooth && !$0.isVirtualOrAggregate })
    }

    /// macOS switches the default output to a Bluetooth speaker when it connects.
    /// Move it back so only Spotify plays on the speaker.
    private func keepDefaultOutputOff(_ speaker: OutputDevice) {
        guard CA.defaultOutput() == speaker.id, let mac = macOutput() else { return }
        displacedDefaultUID = speaker.uid
        CA.setDefaultOutput(mac.id)
    }

    private func restoreDefaultOutput() {
        guard let uid = displacedDefaultUID else { return }
        displacedDefaultUID = nil
        if let device = OutputDevice.all().first(where: { $0.uid == uid }) {
            CA.setDefaultOutput(device.id)
        }
    }

    // MARK: - Build and tear down

    struct RouteError: LocalizedError {
        let step: String
        let status: OSStatus
        var errorDescription: String? { "Couldn't \(step) (error \(status))" }
    }

    private func build(processes: [AudioObjectID], speaker: OutputDevice) throws {
        let tap = CATapDescription(stereoMixdownOfProcesses: processes)
        tap.uuid = UUID()
        tap.name = "Detour"
        tap.isPrivate = true
        tap.muteBehavior = .muted

        var newTap = AudioObjectID(kAudioObjectUnknown)
        var err = AudioHardwareCreateProcessTap(tap, &newTap)
        guard err == noErr else { throw RouteError(step: "capture Spotify audio", status: err) }
        tapID = newTap

        let description: [String: Any] = [
            kAudioAggregateDeviceNameKey: "Detour",
            kAudioAggregateDeviceUIDKey: "detour-" + UUID().uuidString,
            kAudioAggregateDeviceMainSubDeviceKey: speaker.uid,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: speaker.uid]],
            kAudioAggregateDeviceTapListKey: [[
                kAudioSubTapUIDKey: tap.uuid.uuidString,
                kAudioSubTapDriftCompensationKey: true,
            ]],
        ]
        var newAggregate = AudioObjectID(kAudioObjectUnknown)
        err = AudioHardwareCreateAggregateDevice(description as CFDictionary, &newAggregate)
        guard err == noErr else { throw RouteError(step: "connect to \(speaker.name)", status: err) }
        aggregateID = newAggregate

        // The tap's channels come last in the aggregate's input list.
        let format = CA.value(tapID, kAudioTapPropertyFormat, AudioStreamBasicDescription())
        let tapChannels = Int(format?.mChannelsPerFrame ?? 2)

        var procID: AudioDeviceIOProcID?
        err = AudioDeviceCreateIOProcIDWithBlock(&procID, aggregateID, nil) { _, input, _, output, _ in
            AudioRouter.copy(input, to: output, tapChannels: tapChannels)
        }
        guard err == noErr, let procID else { throw RouteError(step: "start audio", status: err) }
        ioProcID = procID

        err = AudioDeviceStart(aggregateID, procID)
        guard err == noErr else { throw RouteError(step: "start audio", status: err) }
    }

    private func teardown() {
        if aggregateID != kAudioObjectUnknown {
            if let ioProcID {
                AudioDeviceStop(aggregateID, ioProcID)
                AudioDeviceDestroyIOProcID(aggregateID, ioProcID)
            }
            AudioHardwareDestroyAggregateDevice(aggregateID)
        }
        if tapID != kAudioObjectUnknown {
            AudioHardwareDestroyProcessTap(tapID) // Unmutes Spotify on the Mac.
        }
        ioProcID = nil
        aggregateID = AudioObjectID(kAudioObjectUnknown)
        tapID = AudioObjectID(kAudioObjectUnknown)
        routeKey = nil
    }

    // MARK: - Realtime copy

    /// Copies the tap's float32 channels into the speaker's output buffers.
    /// Output channels beyond the tap's count wrap around (mono to stereo, stereo to 4ch, and so on).
    /// Runs on the realtime audio thread, so it allocates nothing.
    static func copy(_ input: UnsafePointer<AudioBufferList>,
                     to output: UnsafeMutablePointer<AudioBufferList>,
                     tapChannels: Int) {
        let inList = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        let outList = UnsafeMutableAudioBufferListPointer(output)

        for buffer in outList {
            if let data = buffer.mData { memset(data, 0, Int(buffer.mDataByteSize)) }
        }

        var totalIn = 0
        for buffer in inList { totalIn += Int(buffer.mNumberChannels) }
        let tapCount = min(tapChannels, totalIn)
        guard tapCount > 0 else { return }
        let tapOffset = totalIn - tapCount

        var outChannel = 0
        for outBuffer in outList {
            let outChannels = max(Int(outBuffer.mNumberChannels), 1)
            defer { outChannel += outChannels }
            guard let out = outBuffer.mData?.assumingMemoryBound(to: Float.self) else { continue }
            let outFrames = Int(outBuffer.mDataByteSize) / MemoryLayout<Float>.size / outChannels

            for c in 0..<outChannels {
                let source = tapOffset + (outChannel + c) % tapCount
                var first = 0
                for inBuffer in inList {
                    let inChannels = Int(inBuffer.mNumberChannels)
                    defer { first += inChannels }
                    guard source < first + inChannels else { continue }
                    guard let src = inBuffer.mData?.assumingMemoryBound(to: Float.self), inChannels > 0 else { break }
                    let inFrames = Int(inBuffer.mDataByteSize) / MemoryLayout<Float>.size / inChannels
                    let local = source - first
                    for f in 0..<min(outFrames, inFrames) {
                        out[f * outChannels + c] = src[f * inChannels + local]
                    }
                    break
                }
            }
        }
    }

    // MARK: - Change listeners

    private func installListeners() {
        guard !listenersInstalled else { return }
        listenersInstalled = true
        let selectors = [
            kAudioHardwarePropertyDevices,             // speaker connects or disconnects
            kAudioHardwarePropertyDefaultOutputDevice, // macOS switches output to the speaker
            kAudioHardwarePropertyProcessObjectList,   // Spotify starts, quits, or starts playing
        ]
        for selector in selectors {
            var addr = CA.address(selector)
            AudioObjectAddPropertyListenerBlock(CA.system, &addr, DispatchQueue.main) { [weak self] _, _ in
                self?.reconcile()
            }
        }
    }
}
