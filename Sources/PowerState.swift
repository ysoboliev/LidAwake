import Foundation
import IOKit
import IOKit.ps

enum PowerState {
    /// The `pmset disablesleep` flag, read from IOPMrootDomain (no privileges needed).
    static func keepingAwake() -> Bool {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard service != IO_OBJECT_NULL else { return false }
        defer { IOObjectRelease(service) }
        let value = IORegistryEntryCreateCFProperty(service, "SleepDisabled" as CFString, kCFAllocatorDefault, 0)
        return (value?.takeRetainedValue() as? Bool) ?? false
    }

    /// kIOPMACPowerKey ("AC Power") or kIOPMBatteryPowerKey ("Battery Power").
    static func powerSource() -> String {
        let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue()
        return info.flatMap { IOPSGetProvidingPowerSourceType($0)?.takeUnretainedValue() as String? } ?? ""
    }
}

/// A keep-awake session started from LidAwake, kept across relaunches.
struct WakeTimer: Codable {
    /// Durations in minutes; 0 = until turned off.
    static let presets = [30, 60, 120, 180, 240, 360, 480, 0]
    private static let key = "session"

    let minutes: Int
    let start: Date
    var end: Date? { minutes == 0 ? nil : start.addingTimeInterval(Double(minutes) * 60) }

    /// "2h" (narrow), "2 hr" (abbreviated), "2 hours" (wide).
    static func duration(_ minutes: Int, _ width: Duration.UnitsFormatStyle.UnitWidth) -> String {
        Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: width))
    }

    /// "2h", or "∞" for until turned off.
    static func label(_ minutes: Int) -> String { minutes == 0 ? "∞" : duration(minutes, .narrow) }

    static func load() -> WakeTimer? {
        UserDefaults.standard.data(forKey: key).flatMap { try? PropertyListDecoder().decode(WakeTimer.self, from: $0) }
    }

    static func save(_ timer: WakeTimer?) {
        if let data = timer.flatMap({ try? PropertyListEncoder().encode($0) }) {
            UserDefaults.standard.set(data, forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }
}
