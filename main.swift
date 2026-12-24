import AppKit
import AVFoundation

// MARK: - Camera

final class CameraController {
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "camcheck.session")
    private var configured = false
    private(set) var deviceName = ""

    enum StartResult { case running, denied, noCamera }

    func start(completion: @escaping (StartResult) -> Void) {
        let finish: (StartResult) -> Void = { r in DispatchQueue.main.async { completion(r) } }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            run(finish)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { ok in
                if ok { self.run(finish) } else { finish(.denied) }
            }
        default:
            finish(.denied)
        }
    }

    private func run(_ finish: @escaping (StartResult) -> Void) {
        queue.async {
            if !self.configured {
                guard let device = AVCaptureDevice.default(for: .video),
                      let input = try? AVCaptureDeviceInput(device: device),
                      self.session.canAddInput(input) else {
                    finish(.noCamera)
                    return
                }
                self.session.beginConfiguration()
                self.session.sessionPreset = .high
                self.session.addInput(input)
                self.session.commitConfiguration()
                self.deviceName = device.localizedName
                self.configured = true
            }
            if !self.session.isRunning { self.session.startRunning() }
            finish(.running)
        }
    }

    func stop() {
        queue.async {
            if self.session.isRunning { self.session.stopRunning() }
        }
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
    private let status = NSTextField(labelWithString: "")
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

        status.font = .systemFont(ofSize: 11)
        status.textColor = .secondaryLabelColor
        status.lineBreakMode = .byTruncatingTail
        status.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(status)

        let quit = NSButton(title: "Quit", target: NSApp, action: #selector(NSApplication.terminate(_:)))
        quit.bezelStyle = .rounded
        quit.controlSize = .small
        quit.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(quit)

        NSLayoutConstraint.activate([
            preview.topAnchor.constraint(equalTo: root.topAnchor),
            preview.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            preview.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            preview.heightAnchor.constraint(equalToConstant: 270),

            message.centerXAnchor.constraint(equalTo: preview.centerXAnchor),
            message.centerYAnchor.constraint(equalTo: preview.centerYAnchor),
            message.widthAnchor.constraint(lessThanOrEqualToConstant: 400),

            status.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 12),
            status.centerYAnchor.constraint(equalTo: quit.centerYAnchor),
            status.trailingAnchor.constraint(lessThanOrEqualTo: quit.leadingAnchor, constant: -8),

            quit.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -10),
            quit.topAnchor.constraint(equalTo: preview.bottomAnchor, constant: 7),
        ])

        view = root
    }

    func begin() {
        status.stringValue = "Starting camera…"
        message.isHidden = true
        camera.start { [weak self] result in
            guard let self else { return }
            switch result {
            case .running:
                self.preview.applyMirroring()
                self.status.stringValue = self.camera.deviceName
            case .denied:
                self.status.stringValue = "No camera access"
                self.message.stringValue = "Camera access is off for CamCheck.\nTurn it on in System Settings → Privacy & Security → Camera."
                self.message.isHidden = false
            case .noCamera:
                self.status.stringValue = "No camera found"
                self.message.stringValue = "No camera found."
                self.message.isHidden = false
            }
        }
    }

    func end() { camera.stop() }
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
            let image = NSImage(systemSymbolName: "web.camera", accessibilityDescription: "CamCheck")
                ?? NSImage(systemSymbolName: "video", accessibilityDescription: "CamCheck")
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

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
