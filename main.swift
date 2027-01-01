import AppKit
import AVFoundation
import ServiceManagement

// MARK: - Open at login

/// The app's entry in System Settings → General → Login Items.
enum LoginItem {
    static var isOn: Bool { SMAppService.mainApp.status == .enabled }

    /// True when the entry exists but has been switched off in System Settings.
    static var needsApproval: Bool { SMAppService.mainApp.status == .requiresApproval }

    static func set(_ on: Bool) throws {
        let service = SMAppService.mainApp
        if on {
            if service.status != .enabled { try service.register() }
        } else if service.status == .enabled || service.status == .requiresApproval {
            try service.unregister()
        }
    }
}

// MARK: - Camera

final class CameraController {
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "camera-check.session")
    private var currentInput: AVCaptureDeviceInput?
    private static let defaultsKey = "cameraID"

    enum StartResult { case running, denied, noCamera }

    /// The camera currently feeding the preview, if any.
    private(set) var currentID: String?

    /// Every connected camera: built-in, external (USB etc.) and iPhone via Continuity Camera.
    static func devices() -> [AVCaptureDevice] {
        var types: [AVCaptureDevice.DeviceType] = [.builtInWideAngleCamera]
        if #available(macOS 14.0, *) {
            types += [.external, .continuityCamera]
        } else {
            types.append(.externalUnknown)
        }
        return AVCaptureDevice.DiscoverySession(
            deviceTypes: types, mediaType: .video, position: .unspecified
        ).devices
    }

    /// The remembered camera if it is still connected, otherwise the system default.
    static func preferredDevice() -> AVCaptureDevice? {
        let all = devices()
        if let saved = UserDefaults.standard.string(forKey: defaultsKey),
           let match = all.first(where: { $0.uniqueID == saved }) {
            return match
        }
        return AVCaptureDevice.default(for: .video) ?? all.first
    }

    func start(completion: @escaping (StartResult) -> Void) {
        authorize(completion) { finish in
            // Keep the camera already in use unless it has been unplugged.
            if let current = self.currentInput?.device, current.isConnected {
                self.ensureRunning()
                finish(.running)
            } else if let device = Self.preferredDevice(), self.use(device) {
                self.ensureRunning()
                finish(.running)
            } else {
                finish(.noCamera)
            }
        }
    }

    /// Switch to the camera with this ID and remember it for next time.
    func select(id: String, completion: @escaping (StartResult) -> Void) {
        UserDefaults.standard.set(id, forKey: Self.defaultsKey)
        authorize(completion) { finish in
            if let device = Self.devices().first(where: { $0.uniqueID == id }), self.use(device) {
                self.ensureRunning()
                finish(.running)
            } else {
                finish(.noCamera)
            }
        }
    }

    func stop() {
        queue.async {
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    // Checks camera permission, then runs `work` on the session queue.
    private func authorize(_ completion: @escaping (StartResult) -> Void,
                           then work: @escaping (@escaping (StartResult) -> Void) -> Void) {
        let finish: (StartResult) -> Void = { r in DispatchQueue.main.async { completion(r) } }
        let go = { self.queue.async { work(finish) } }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            go()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { ok in
                if ok { go() } else { finish(.denied) }
            }
        default:
            finish(.denied)
        }
    }

    // Session queue only. Makes `device` the session's single input.
    private func use(_ device: AVCaptureDevice) -> Bool {
        if currentInput?.device.uniqueID == device.uniqueID { return true }
        guard let input = try? AVCaptureDeviceInput(device: device) else { return false }

        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .high
        let old = currentInput
        if let old { session.removeInput(old) }
        guard session.canAddInput(input) else {
            if let old, session.canAddInput(old) { session.addInput(old) }
            return false
        }
        session.addInput(input)
        currentInput = input
        currentID = device.uniqueID
        return true
    }

    private func ensureRunning() {
        if !session.isRunning { session.startRunning() }
    }
}

// MARK: - Preview view

final class PreviewView: NSView {
    let previewLayer: AVCaptureVideoPreviewLayer

    init(session: AVCaptureSession) {
        previewLayer = AVCaptureVideoPreviewLayer(session: session)
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        previewLayer.videoGravity = .resizeAspectFill
        layer?.addSublayer(previewLayer)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        previewLayer.frame = bounds
        CATransaction.commit()
    }

    /// Mirror the image so it behaves like a mirror (as meeting apps show you to yourself).
    func applyMirroring() {
        guard let c = previewLayer.connection, c.isVideoMirroringSupported else { return }
        c.automaticallyAdjustsVideoMirroring = false
        c.isVideoMirrored = true
    }
}

// MARK: - Popover content

final class CamViewController: NSViewController {
    let camera: CameraController
    private var preview: PreviewView!
    private let picker = NSPopUpButton(frame: .zero, pullsDown: false)
    private let nextButton = NSButton()
    private let loginBox = NSButton(checkboxWithTitle: "Open at login", target: nil, action: nil)
    private let message = NSTextField(wrappingLabelWithString: "")

    init(camera: CameraController) {
        self.camera = camera
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func loadView() {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 480, height: 306))

        preview = PreviewView(session: camera.session)
        preview.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(preview)

        message.alignment = .center
        message.textColor = .white
        message.translatesAutoresizingMaskIntoConstraints = false
        message.isHidden = true
        root.addSubview(message)

        picker.controlSize = .small
        picker.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        picker.target = self
        picker.action = #selector(pickerChanged)
        picker.setAccessibilityLabel("Camera")
        picker.translatesAutoresizingMaskIntoConstraints = false
        // A long camera name is shortened rather than pushing the other controls out.
        picker.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        root.addSubview(picker)

        nextButton.image = NSImage(systemSymbolName: "arrow.triangle.2.circlepath", accessibilityDescription: nil)
        nextButton.imagePosition = .imageOnly
        nextButton.bezelStyle = .rounded
        nextButton.controlSize = .small
        nextButton.toolTip = "Next camera"
        nextButton.setAccessibilityLabel("Next camera")
        nextButton.target = self
        nextButton.action = #selector(nextCamera)
        nextButton.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(nextButton)

        loginBox.controlSize = .small
        loginBox.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        loginBox.target = self
        loginBox.action = #selector(loginChanged)
        loginBox.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(loginBox)

        NSLayoutConstraint.activate([
            preview.topAnchor.constraint(equalTo: root.topAnchor),
            preview.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            preview.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            preview.heightAnchor.constraint(equalToConstant: 270),

            message.centerXAnchor.constraint(equalTo: preview.centerXAnchor),
            message.centerYAnchor.constraint(equalTo: preview.centerYAnchor),
            message.widthAnchor.constraint(lessThanOrEqualToConstant: 400),

            picker.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 10),
            picker.topAnchor.constraint(equalTo: preview.bottomAnchor, constant: 7),
            picker.widthAnchor.constraint(lessThanOrEqualToConstant: 320),

            nextButton.leadingAnchor.constraint(equalTo: picker.trailingAnchor, constant: 6),
            nextButton.centerYAnchor.constraint(equalTo: picker.centerYAnchor),
            nextButton.trailingAnchor.constraint(lessThanOrEqualTo: loginBox.leadingAnchor, constant: -10),

            loginBox.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -10),
            loginBox.centerYAnchor.constraint(equalTo: picker.centerYAnchor),
        ])

        view = root
    }

    func begin() {
        message.isHidden = true
        // Read again every time: the setting can also be changed in System Settings.
        loginBox.state = LoginItem.isOn ? .on : .off
        reloadPicker(selecting: camera.currentID ?? CameraController.preferredDevice()?.uniqueID)
        camera.start { [weak self] in self?.handle($0) }
    }

    func end() { camera.stop() }

    @objc private func pickerChanged() {
        guard let id = picker.selectedItem?.representedObject as? String else { return }
        message.isHidden = true
        camera.select(id: id) { [weak self] in self?.handle($0) }
    }

    /// Moves to the next camera in the list, going back to the first after the last.
    @objc private func nextCamera() {
        guard picker.numberOfItems > 1 else { return }
        picker.selectItem(at: (picker.indexOfSelectedItem + 1) % picker.numberOfItems)
        pickerChanged()
    }

    @objc private func loginChanged() {
        let on = loginBox.state == .on
        message.isHidden = true
        do {
            try LoginItem.set(on)
        } catch {
            show("Couldn't change the login setting.\n\(error.localizedDescription)")
        }
        if on && LoginItem.needsApproval {
            show("Allow camera-check in System Settings → General → Login Items.")
        }
        loginBox.state = LoginItem.isOn ? .on : .off
    }

    private func handle(_ result: CameraController.StartResult) {
        switch result {
        case .running:
            preview.applyMirroring()
            message.isHidden = true
            selectInPicker(camera.currentID)
        case .denied:
            show("Camera access is off for camera-check.\nTurn it on in System Settings → Privacy & Security → Camera.")
        case .noCamera:
            show(picker.isEnabled ? "That camera isn't available." : "No camera found.")
            selectInPicker(camera.currentID)
        }
    }

    private func show(_ text: String) {
        message.stringValue = text
        message.isHidden = false
    }

    // Rebuilt every time the preview opens, so newly plugged-in cameras appear.
    private func reloadPicker(selecting id: String?) {
        let menu = NSMenu()
        for device in CameraController.devices() {
            let item = NSMenuItem(title: device.localizedName, action: nil, keyEquivalent: "")
            item.representedObject = device.uniqueID
            menu.addItem(item)
        }
        if menu.items.isEmpty {
            menu.addItem(NSMenuItem(title: "No camera", action: nil, keyEquivalent: ""))
            picker.isEnabled = false
        } else {
            picker.isEnabled = true
        }
        picker.menu = menu
        nextButton.isEnabled = picker.isEnabled && menu.items.count > 1
        selectInPicker(id)
    }

    private func selectInPicker(_ id: String?) {
        guard let id,
              let index = picker.itemArray.firstIndex(where: { ($0.representedObject as? String) == id })
        else { return }
        picker.selectItem(at: index)
    }
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private let camera = CameraController()
    private var controller: CamViewController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            let image = NSImage(systemSymbolName: "web.camera", accessibilityDescription: "camera-check")
                ?? NSImage(systemSymbolName: "video", accessibilityDescription: "camera-check")
            image?.isTemplate = true
            button.image = image
            button.target = self
            button.action = #selector(toggle)
        }

        controller = CamViewController(camera: camera)
        popover.contentViewController = controller
        popover.behavior = .transient
        popover.delegate = self
    }

    @objc private func toggle() {
        if popover.isShown {
            popover.performClose(nil)
        } else if let button = statusItem.button {
            NSApp.activate(ignoringOtherApps: true)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            controller.begin()
        }
    }

    // Camera turns off (and the green light goes out) whenever the popover closes.
    func popoverDidClose(_ notification: Notification) {
        controller.end()
    }
}

// `camera-check --open-at-login on` (or `off`) changes the login setting, and `status` prints it.
// Each exits without showing the app. install.sh and uninstall.sh use them.
if let flag = CommandLine.arguments.firstIndex(of: "--open-at-login") {
    let value = CommandLine.arguments.dropFirst(flag + 1).first
    if value == "status" {
        print(LoginItem.isOn ? "on" : LoginItem.needsApproval ? "off in System Settings" : "off")
        exit(0)
    }
    guard value == "on" || value == "off" else {
        FileHandle.standardError.write(Data("usage: camera-check --open-at-login on|off|status\n".utf8))
        exit(64)
    }
    do {
        try LoginItem.set(value == "on")
    } catch {
        FileHandle.standardError.write(Data("camera-check: \(error.localizedDescription)\n".utf8))
        exit(1)
    }
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
