import AppKit

// `Detour --probe` prints what Detour can see, for troubleshooting.
if CommandLine.arguments.contains("--probe") {
    print("Spotify audio processes:", SpotifyProcesses.objects())
    print("Default output:", CA.defaultOutput().map(String.init) ?? "none")
    for device in OutputDevice.all() {
        let kind = device.isBluetooth ? "bluetooth" : device.isBuiltIn ? "built-in" : "other"
        print("Output \(device.id): \(device.name) [\(kind)] uid=\(device.uid)")
    }
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
