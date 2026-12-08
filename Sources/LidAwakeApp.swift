import AppKit
import IOKit.ps
import LocalAuthentication
import ServiceManagement
import SwiftUI

@main
struct LidAwakeApp: App {
    @StateObject private var controller = Controller.shared

    var body: some Scene {
        MenuBarExtra {
            Panel(c: controller)
        } label: {
            HStack(spacing: 3) {
                Image(systemName: PowerState.symbol(controller.keepingAwake))
                if let end = controller.active?.end {
                    Text(Duration.seconds(max(0, end.timeIntervalSinceNow))
                        .formatted(.time(pattern: .hourMinute(padHourToLength: 1, roundSeconds: .up))))
                }
            }
        }
        .menuBarExtraStyle(.window)
    }
}

struct Panel: View {
    @ObservedObject var c: Controller

    var body: some View {
        let awake = c.keepingAwake, active = c.active
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                StateIcon(awake: awake)
                StatusText(awake: awake, active: active)
            }
            if !awake, !c.timers.isEmpty {
                TimersCard(timers: c.timers, powerSource: c.powerSource)
            }

            Text("Keep awake for").font(.caption).foregroundStyle(.secondary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                ForEach(WakeTimer.presets, id: \.self) { minutes in
                    Button { c.keepAwake(minutes: minutes) } label: {
                        Chip(text: WakeTimer.label(minutes), fill: active?.minutes == minutes ? PowerState.gradient(true) : nil)
                    }
                }
            }
            if awake {
                HStack(spacing: 6) {
                    Button { c.turnOffScreen() } label: { Chip(text: "Turn Off Screen", symbol: "display") }
                    Button { c.allowSleep() } label: {
                        Chip(text: "Allow Sleep", symbol: PowerState.symbol(false), fill: PowerState.gradient(false))
                    }
                }
            }
            if let error = c.lastError {
                Text(error).font(.caption).foregroundStyle(.red)
            }

            Divider()
            HStack {
                Toggle("Launch at login", isOn: Binding(get: { c.launchAtLogin }, set: { c.setLaunchAtLogin($0) }))
                    .toggleStyle(.checkbox)
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
                    .keyboardShortcut("q")
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
            }
            .font(.caption)
        }
        .buttonStyle(.plain)
        .padding(16)
        .frame(width: 300)
        .disabled(c.busy)
        .onAppear { // picks up changes made in Terminal or System Settings
            c.refresh()
            c.loadTimers()
        }
    }
}

@MainActor
final class Controller: ObservableObject {
    static let shared = Controller()

    @Published private(set) var keepingAwake = PowerState.keepingAwake() {
        didSet { if oldValue, !keepingAwake { loadTimers() } } // the helper just restored the battery timers
    }
    /// The keep-awake session started here, while it lasts.
    @Published private(set) var session = WakeTimer.load() {
        didSet { WakeTimer.save(session) }
    }
    @Published private(set) var launchAtLogin = SMAppService.mainApp.status == .enabled
    /// Normal sleep timers, keyed by power source (kIOPMBatteryPowerKey / kIOPMACPowerKey).
    @Published private(set) var timers: [String: SleepTimers] = [:]
    @Published private(set) var powerSource = PowerState.powerSource()
    @Published private(set) var busy = false
    @Published private(set) var lastError: String?

    /// The session while it is in effect. The 60 s past the deadline give the helper's timer job,
    /// which checks every 15 s, time to restore sleep itself.
    var active: WakeTimer? {
        guard keepingAwake, let session, (session.end ?? .distantFuture) > .now.addingTimeInterval(-60) else { return nil }
        return session
    }
    private var screenOffAt: Date?
    private var strayWakes = 0

    private init() {
        Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { _ in
            Task { @MainActor in Controller.shared.refresh() }
        }.tolerance = 5
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main
        ) { _ in Task { @MainActor in Controller.shared.screenDidWake() } }
        // Plugging in or unplugging moves the "now" badge, even while the panel is open.
        if let source = IOPSCreateLimitedPowerNotification({ _ in
            Task { @MainActor in Controller.shared.powerSource = PowerState.powerSource() }
        }, nil)?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        }
        refresh()
        loadTimers()
    }

    func loadTimers() {
        Task {
            if let text = try? await Helper.exec("/usr/bin/pmset", ["-g", "custom"]) { timers = SleepTimers.parse(text) }
        }
    }

    /// Re-reads the sleep flag (the timer job, pmset in Terminal) every 15 s.
    func refresh() {
        let awake = PowerState.keepingAwake()
        // Publishing redraws the menu bar item (~25 ms CPU), so only on a change or to tick a countdown.
        if awake != keepingAwake || active?.end != nil { keepingAwake = awake }
        guard session != nil else { return }
        if !awake {
            session = nil // sleep is back: the session is over
        } else if active == nil {
            // Past the deadline and the timer job didn't restore sleep (e.g. the Mac restarted):
            // do it here, once. Going back to normal needs no Touch ID.
            session = nil
            Task {
                try? await Helper.allowSleep()
                refresh()
            }
        }
    }

    func keepAwake(minutes: Int) {
        let next = WakeTimer(minutes: minutes, start: .now)
        let duration = minutes == 0 ? "until you turn it off" : "for \(WakeTimer.duration(minutes, .wide))"
        perform("keep your Mac awake \(duration)") {
            try await Helper.keepAwake(until: next.end)
            self.session = next
        }
    }

    func allowSleep() {
        perform("restore normal sleep") { try await Helper.allowSleep() }
    }

    /// Turns the screen off while the Mac keeps running (it then locks per the Mac's lock settings).
    func turnOffScreen() {
        Task {
            try? await Task.sleep(for: .milliseconds(500)) // let the click finish first
            strayWakes = 0
            await sleepDisplay()
        }
    }

    /// A finger or palm resting on the trackpad wakes the display within a second of it turning off
    /// (measured in the power log); a key press that wakes it isn't visible to apps, so timing is the
    /// signal: a wake within 2 s is stray and gets turned off again (up to 3 times), later ones are yours.
    private func screenDidWake() {
        guard let off = screenOffAt, -off.timeIntervalSinceNow < 2, strayWakes < 3 else { return }
        strayWakes += 1
        Task { await sleepDisplay() }
    }

    private func sleepDisplay() async {
        screenOffAt = .now
        do { try await Helper.exec("/usr/bin/pmset", ["displaysleepnow"]) } catch { lastError = error.localizedDescription }
    }

    func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            lastError = "Launch at Login: \(error.localizedDescription)"
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    /// Touch ID, then `action`. The first time, the helper's install (admin password) is the confirmation.
    private func perform(_ reason: String, _ action: @escaping () async throws -> Void) {
        guard !busy else { return }
        busy = true
        lastError = nil
        NSApp.activate(ignoringOtherApps: true)
        Task {
            do {
                if Helper.isInstalled { try await confirm(reason) } else { try Helper.install() }
                try await action()
            } catch is CancellationError {
            } catch {
                lastError = error.localizedDescription
            }
            busy = false
            refresh()
        }
    }

    /// Touch ID, or the account password; cancelling throws CancellationError.
    private func confirm(_ reason: String) async throws {
        do {
            _ = try await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        } catch let error as LAError where error.code == .userCancel || error.code == .systemCancel {
            throw CancellationError()
        }
    }
}
