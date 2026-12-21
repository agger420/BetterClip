import Cocoa
import Carbon

class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var folderMenuItem: NSMenuItem!
    private var hotKeyRef: EventHotKeyRef?
    private var isCapturing = false

    private let folderKey = "BetterClipSaveFolder"

    private var saveFolderURL: URL {
        get {
            if let path = UserDefaults.standard.string(forKey: folderKey) {
                return URL(fileURLWithPath: path, isDirectory: true)
            }
            return FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Desktop", isDirectory: true)
        }
        set {
            UserDefaults.standard.set(newValue.path, forKey: folderKey)
            updateFolderLabel()
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenuBar()
        registerGlobalHotKey()
    }

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "camera.viewfinder", accessibilityDescription: "BetterClip")
        }

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Take Screenshot (⇧⌘4)", action: #selector(takeScreenshot), keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())

        folderMenuItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        folderMenuItem.isEnabled = false
        menu.addItem(folderMenuItem)
        updateFolderLabel()

        menu.addItem(NSMenuItem(title: "Choose Save Folder...", action: #selector(chooseFolder), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Open Save Folder", action: #selector(openFolder), keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Quit BetterClip", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        statusItem.menu = menu
    }

    private func updateFolderLabel() {
        let displayPath = saveFolderURL.path.replacingOccurrences(
            of: FileManager.default.homeDirectoryForCurrentUser.path,
            with: "~"
        )
        folderMenuItem?.title = "Folder: \(displayPath)"
    }

    private func registerGlobalHotKey() {
        var hotKeyID = EventHotKeyID(signature: OSType(0x43534E50), id: 1) // "CSNP"
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let callback: EventHandlerUPP = { _, _, userData in
            guard let userData = userData else { return noErr }
            let delegate = Unmanaged<AppDelegate>.fromOpaque(userData).takeUnretainedValue()
            DispatchQueue.main.async {
                delegate.takeScreenshot()
            }
            return noErr
        }

        InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            nil
        )

        // Register Shift + Command + S
        RegisterEventHotKey(
            UInt32(kVK_ANSI_S),
            UInt32(shiftKey | cmdKey),
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
    }

    @objc func takeScreenshot() {
        guard !isCapturing else { return }
        isCapturing = true

        let folder = saveFolderURL
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        let fileName = "Screenshot \(formatter.string(from: Date())).png"
        let fileURL = folder.appendingPathComponent(fileName)

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            defer {
                DispatchQueue.main.async { self?.isCapturing = false }
            }

            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            process.arguments = ["-i", fileURL.path]

            do {
                try process.run()
                process.waitUntilExit()
            } catch {
                return
            }

            // Only copy to clipboard if the user completed the capture (didn't press Esc)
            guard FileManager.default.fileExists(atPath: fileURL.path),
                  let image = NSImage(contentsOf: fileURL) else {
                return
            }

            DispatchQueue.main.async {
                let pasteboard = NSPasteboard.general
                ThumbnailPreviewManager.shared.show(image: image, fileURL: fileURL)
                pasteboard.clearContents()
                pasteboard.writeObjects([image])
            }
        }
    }

    @objc private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.directoryURL = saveFolderURL
        panel.prompt = "Select Folder"

        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK, let url = panel.url {
            saveFolderURL = url
        }
    }

    @objc private func openFolder() {
        NSWorkspace.shared.open(saveFolderURL)
    }
}

class ClickableImageView: NSImageView {
    var onClick: (() -> Void)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        return true
    }

    override func mouseDown(with event: NSEvent) {
        onClick?()
    }
}

//Preview
class ThumbnailPreviewManager {
    static let shared = ThumbnailPreviewManager()
    private var panel: NSPanel?
    private var dismissWorkItem: DispatchWorkItem?

    func show(image: NSImage, fileURL: URL, duration: TimeInterval = 5.0) {
        DispatchQueue.main.async {
            self.dismissImmediately()

            let maxWidth: CGFloat = 200
            let maxHeight: CGFloat = 125
            let aspect = image.size.width / max(image.size.height, 1)

            var width = maxWidth
            var height = width / max(aspect, 0.2)
            if height > maxHeight {
                height = maxHeight
                width = height * aspect
            }
            width = max(width, 90)
            height = max(height, 60)

            let screenFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
            let margin: CGFloat = 20
            let rect = NSRect(
                x: screenFrame.maxX - width - margin,
                y: screenFrame.minY + margin,
                width: width,
                height: height
            )

            let panel = NSPanel(
                contentRect: rect,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.level = .floating
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = true
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

            let container = NSView(frame: NSRect(origin: .zero, size: rect.size))
            container.wantsLayer = true
            container.layer?.masksToBounds = true
            container.layer?.borderWidth = 1
            container.layer?.borderColor = NSColor.white.withAlphaComponent(0.85).cgColor
            container.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.2).cgColor

            let imageView = ClickableImageView(frame: container.bounds)
            imageView.image = image
            imageView.imageScaling = .scaleProportionallyUpOrDown
            imageView.autoresizingMask = [.width, .height]
            imageView.onClick = { [weak self] in
                self?.dismissImmediately()
                NSWorkspace.shared.open(
                    [fileURL],
                    withApplicationAt: URL(fileURLWithPath: "/System/Applications/Preview.app"),
                    configuration: NSWorkspace.OpenConfiguration(),
                    completionHandler: nil
                )
            }
            container.addSubview(imageView)

            panel.contentView = container
            panel.alphaValue = 0
            panel.orderFrontRegardless()

            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.2
                panel.animator().alphaValue = 1
            }

            self.panel = panel

            let workItem = DispatchWorkItem { [weak self] in
                self?.fadeOutAndClose()
            }
            self.dismissWorkItem = workItem
            DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: workItem)
        }
    }

    private func fadeOutAndClose() {
        guard let panel = self.panel else { return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.3
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            if self?.panel === panel {
                panel.orderOut(nil)
                self?.panel = nil
            }
        })
    }

    private func dismissImmediately() {
        dismissWorkItem?.cancel()
        dismissWorkItem = nil
        panel?.orderOut(nil)
        panel = nil
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory) // Menu bar only, no Dock icon
app.run()