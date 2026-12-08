import IOKit.ps
import SwiftUI

/// Normal sleep timers for one power source (`pmset -g custom`), in minutes; 0 = never.
struct SleepTimers {
    var sleep = 0, display = 0

    /// What happens when idle. macOS holds the Mac awake while the screen is on ("Powerd - Prevent
    /// sleep while display is on"), so it sleeps at the later of the two timers.
    var summary: String {
        if display == 0 { return "Screen stays on · never sleeps" }
        if sleep == 0 { return "Screen off after \(Self.text(display)) · never sleeps" }
        if sleep <= display { return "Screen off after \(Self.text(display)) · sleeps right after" }
        return "Screen off after \(Self.text(display)) · sleeps after \(Self.text(sleep))"
    }

    private static func text(_ minutes: Int) -> String { WakeTimer.duration(minutes, .abbreviated) }

    /// Parses `pmset -g custom`: unindented section headers ("Battery Power:", "AC Power:", which
    /// equal kIOPMBatteryPowerKey / kIOPMACPowerKey) followed by indented "sleep 10", "displaysleep 5".
    static func parse(_ text: String) -> [String: SleepTimers] {
        var result: [String: SleepTimers] = [:], section = ""
        for line in text.split(separator: "\n") {
            if !line.hasPrefix(" ") { section = String(line.dropLast()); continue }
            let field = line.split(whereSeparator: \.isWhitespace)
            guard field.count >= 2, let value = Int(field[1]) else { continue }
            if field[0] == "sleep" { result[section, default: .init()].sleep = value }
            if field[0] == "displaysleep" { result[section, default: .init()].display = value }
        }
        return result
    }
}

/// The normal sleep settings for battery and charger, with the current source marked "now".
struct TimersCard: View {
    let timers: [String: SleepTimers]
    let powerSource: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("When idle (no keyboard or trackpad use)").font(.caption2).foregroundStyle(.tertiary)
            row("On battery", "battery.75percent", kIOPMBatteryPowerKey)
            row("On charger", "powerplug.fill", kIOPMACPowerKey)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color.primary.opacity(0.05), in: .rect(cornerRadius: 8))
    }

    private func row(_ label: String, _ symbol: String, _ key: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol).foregroundStyle(.secondary).frame(width: 18)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text(label).font(.caption.weight(.semibold))
                    if key == powerSource {
                        Text("now").font(.caption2.weight(.semibold)).foregroundStyle(.white)
                            .padding(.horizontal, 6).padding(.vertical, 1)
                            .background(PowerState.gradient(false), in: .capsule)
                    }
                }
                Text(timers[key]?.summary ?? "—").font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
