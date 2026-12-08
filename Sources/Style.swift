import SwiftUI

extension PowerState {
    static func symbol(_ awake: Bool) -> String { awake ? "sun.max.fill" : "moon.zzz.fill" }
    /// Gradient stops: teal → blue for awake, violet → indigo for normal sleep.
    static func colors(_ awake: Bool) -> [Color] {
        awake ? [Color(red: 0.18, green: 0.83, blue: 0.75), Color(red: 0.14, green: 0.52, blue: 0.96)]
              : [Color(red: 0.55, green: 0.42, blue: 0.98), Color(red: 0.31, green: 0.24, blue: 0.80)]
    }
    static func tint(_ awake: Bool) -> Color { colors(awake)[0] }
    static func gradient(_ awake: Bool) -> LinearGradient {
        LinearGradient(colors: colors(awake), startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

/// White symbol on a round gradient badge.
struct StateIcon: View {
    let awake: Bool

    var body: some View {
        Image(systemName: PowerState.symbol(awake))
            .font(.system(size: 19, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 40, height: 40)
            .background(Circle().fill(PowerState.gradient(awake)))
            .shadow(color: PowerState.tint(awake).opacity(0.45), radius: 6, y: 2)
    }
}

/// Title, "1:52:13 left · until 3:40 PM" (or the plain state), and the remaining-time bar.
struct StatusText: View {
    let awake: Bool
    let active: WakeTimer?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(awake ? "Staying awake" : "Normal sleep").font(.headline)
            Group {
                if let end = active?.end {
                    Text(timerInterval: min(Date.now, end)...end, countsDown: true).monospacedDigit()
                        + Text(" left · until \(end.formatted(date: .omitted, time: .shortened))")
                } else {
                    Text(awake ? "Until you turn it off" : "Sleeps when the lid closes")
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            if let active, let end = active.end {
                ProgressView(timerInterval: active.start...end, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                    .tint(PowerState.tint(true))
            }
        }
    }
}

struct Chip: View {
    let text: String
    var symbol: String?
    /// nil = plain.
    var fill: LinearGradient?

    var body: some View {
        Group {
            if let symbol { Label(text, systemImage: symbol) } else { Text(text) }
        }
        .font(.callout.weight(.semibold))
        .frame(maxWidth: .infinity, minHeight: 30)
        .foregroundStyle(fill == nil ? Color.primary : Color.white)
        .background(fill.map { AnyShapeStyle($0) } ?? AnyShapeStyle(Color.primary.opacity(0.08)), in: .rect(cornerRadius: 8))
        .contentShape(.rect(cornerRadius: 8))
    }
}
