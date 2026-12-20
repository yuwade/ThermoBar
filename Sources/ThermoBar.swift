import AppKit
import SwiftUI

@MainActor
final class Monitor: ObservableObject {
    @Published private(set) var history = History()
    @Published private(set) var logError: String?
    @Published var compact = UserDefaults.standard.object(forKey: "compact") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(compact, forKey: "compact")
            updateLabel()
        }
    }
    static let intervals = [2, 5, 10, 30, 60]
    @Published var interval: Int = {
        let seconds = UserDefaults.standard.integer(forKey: "interval")
        return intervals.contains(seconds) ? seconds : 5
    }() {
        didSet {
            UserDefaults.standard.set(interval, forKey: "interval")
            schedule()
        }
    }

    private let recorder = Recorder()
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var timer: Timer?
    private var busy = false
    private var reconnect = true

    var latest: Sample? { history.samples.last }

    func start(owner: AppDelegate) {
        item.button?.target = owner
        item.button?.action = #selector(AppDelegate.togglePanel)
        updateLabel()
        schedule()
        capture()
    }

    private func schedule() {
        timer?.invalidate()
        let timer = Timer(timeInterval: Double(interval), repeats: true) { [weak self] _ in
            Task { @MainActor in self?.capture() }
        }
        timer.tolerance = min(1, Double(interval) * 0.1)
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func wake() {
        reconnect = true
        schedule()
        capture()
    }

    private func capture() {
        guard !busy else { return }
        busy = true
        let reset = reconnect
        reconnect = false
        Task {
            let result = await recorder.capture(reconnect: reset)
            history.record(result.sample)
            logError = result.error
            updateLabel()
            busy = false
            if reconnect { capture() }
        }
    }

    private func updateLabel() {
        guard let button = item.button else { return }
        let cpu = Sample.text(latest?.cpu, decimals: false)
        let gpu = Sample.text(latest?.gpu, decimals: false)
        let label = compact ? "CPU \(cpu)°\nGPU \(gpu)°" : "CPU \(cpu)°   GPU \(gpu)°"
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        if compact {
            style.maximumLineHeight = 10
            style.minimumLineHeight = 10
        }
        button.attributedTitle = NSAttributedString(string: label, attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: compact ? 9.5 : 12, weight: .semibold),
            .paragraphStyle: style,
            .baselineOffset: compact ? -4.5 : 0
        ])
        button.toolTip = latest?.summary ?? "ThermoBar"
        button.setAccessibilityLabel(button.toolTip)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let monitor = Monitor()
    private let panel = NSPopover()

    func applicationDidFinishLaunching(_ notification: Notification) {
        panel.behavior = .transient
        panel.delegate = self
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(didWake), name: NSWorkspace.didWakeNotification, object: nil
        )
        monitor.start(owner: self)
    }

    @objc private func didWake() { monitor.wake() }

    @objc func togglePanel(_ sender: NSStatusBarButton) {
        if panel.isShown {
            panel.performClose(nil)
        } else {
            let controller = NSHostingController(rootView: Panel(monitor: monitor))
            controller.sizingOptions = [.preferredContentSize]
            panel.contentViewController = controller
            panel.contentSize = controller.view.fittingSize
            panel.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
            panel.contentViewController?.view.window?.makeKey()
        }
    }

    func popoverDidClose(_ notification: Notification) {
        // No chart layout work while the menu is closed.
        panel.contentViewController = nil
    }
}

@main
struct ThermoBar {
    @MainActor
    static func main() {
        if CommandLine.arguments.contains("--sample") {
            let sample = Sensor().read()
            print(sample.summary)
            exit(sample.cpu != nil && sample.gpu != nil ? 0 : 1)
        }

        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = AppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
