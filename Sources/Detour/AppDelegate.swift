import AppKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let router = AudioRouter()
    private var statusItem: NSStatusItem!
    private let menu = NSMenu()

    // Header controls, kept so they can be refreshed in place.
    private let titleLabel = NSTextField(labelWithString: "Spotify to speaker")
    private let statusLabel = NSTextField(labelWithString: "")
    private let toggle = NSSwitch()

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = DetourIcon.menuBarImage()
        statusItem.button?.toolTip = "Detour"

        menu.delegate = self
        statusItem.menu = menu

        router.onChange = { [weak self] _ in self?.refreshHeader() }
        router.start()
        refreshHeader()
    }

    func applicationWillTerminate(_ notification: Notification) {
        router.stop()
    }

    // MARK: - Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let header = NSMenuItem()
        header.view = headerView()
        menu.addItem(header)
        menu.addItem(.separator())

        let speakers = router.bluetoothSpeakers()
        let section = NSMenuItem(title: "Speaker", action: nil, keyEquivalent: "")
        section.isEnabled = false
        menu.addItem(section)
        if speakers.isEmpty {
            let none = NSMenuItem(title: "Connect a Bluetooth speaker", action: nil, keyEquivalent: "")
            none.isEnabled = false
            menu.addItem(none)
        }
        for speaker in speakers {
            let item = NSMenuItem(title: speaker.name, action: #selector(pickSpeaker(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = speaker.uid
            item.image = NSImage(systemSymbolName: "hifispeaker", accessibilityDescription: nil)
            item.state = speaker.uid == router.currentSpeakerUID ? .on : .off
            menu.addItem(item)
        }

        menu.addItem(.separator())
        let login = NSMenuItem(title: "Open at login", action: #selector(toggleLogin(_:)), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)
        menu.addItem(.separator())
        let about = NSMenuItem(title: "About Detour", action: #selector(openAbout(_:)), keyEquivalent: "")
        about.target = self
        menu.addItem(about)
        let support = NSMenuItem(title: "Support Detour", action: #selector(openSupport(_:)), keyEquivalent: "")
        support.target = self
        menu.addItem(support)
        menu.addItem(NSMenuItem(title: "Quit Detour", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        refreshHeader()
    }

    private func headerView() -> NSView {
        titleLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        statusLabel.font = .systemFont(ofSize: 11)
        statusLabel.lineBreakMode = .byTruncatingTail
        toggle.target = self
        toggle.action = #selector(toggleRouting(_:))
        toggle.controlSize = .small

        let labels = NSStackView(views: [titleLabel, statusLabel])
        labels.orientation = .vertical
        labels.alignment = .leading
        labels.spacing = 1

        let row = NSStackView(views: [labels, NSView(), toggle])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.edgeInsets = NSEdgeInsets(top: 6, left: 14, bottom: 6, right: 14)
        row.frame = NSRect(x: 0, y: 0, width: 280, height: 46)
        labels.setContentHuggingPriority(.defaultLow, for: .horizontal)
        labels.widthAnchor.constraint(lessThanOrEqualToConstant: 210).isActive = true
        return row
    }

    private func refreshHeader() {
        let (text, color): (String, NSColor) = {
            switch router.status {
            case .off: return ("Off. All sound plays on this Mac", .secondaryLabelColor)
            case .waitingForSpeaker: return ("Waiting for a Bluetooth speaker", .secondaryLabelColor)
            case .waitingForSpotify(let speaker): return ("Ready. Play Spotify to use \(speaker)", .secondaryLabelColor)
            case .active(let speaker): return ("On. Spotify plays on \(speaker)", .systemGreen)
            case .failed(let message): return (message, .systemRed)
            }
        }()
        statusLabel.stringValue = text
        statusLabel.textColor = color
        toggle.state = router.isEnabled ? .on : .off
        statusItem?.button?.appearsDisabled = !router.isEnabled
        statusItem?.button?.toolTip = "Detour: " + text
    }

    // MARK: - Actions

    @objc private func toggleRouting(_ sender: NSSwitch) {
        router.isEnabled = sender.state == .on
        refreshHeader()
    }

    @objc private func pickSpeaker(_ sender: NSMenuItem) {
        router.preferredSpeakerUID = sender.representedObject as? String
    }

    @objc private func openAbout(_ sender: NSMenuItem) {
        NSWorkspace.shared.open(URL(string: "https://github.com/anujbhatt/detour")!)
    }

    @objc private func openSupport(_ sender: NSMenuItem) {
        NSWorkspace.shared.open(URL(string: "https://github.com/sponsors/anujbhatt")!)
    }

    @objc private func toggleLogin(_ sender: NSMenuItem) {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Couldn't change Open at login"
            alert.informativeText = "Move Detour to your Applications folder and try again."
            alert.runModal()
        }
    }
}
