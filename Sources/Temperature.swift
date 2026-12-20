import Foundation

struct Sample {
    let date: Date
    let cpu: Double?
    let gpu: Double?

    static func measure(at date: Date, read: (String) -> Double) -> Sample {
        // Powered-down M2 Max clusters can report 4.63 or 6.70 degrees.
        func valid(_ key: String) -> Double? {
            let value = read(key)
            return (15...125).contains(value) ? value : nil
        }
        func mean(_ keys: [String]) -> Double? {
            let values = keys.compactMap(valid)
            return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
        }
        let cpu = valid("TCMb") ?? mean([
            "Tp01", "Tp05", "Tp09", "Tp0D", "Tp0X", "Tp0b", "Tp0f", "Tp0j",
            "Tp1h", "Tp1t", "Tp1p", "Tp1l"
        ])
        return Sample(date: date, cpu: cpu, gpu: mean(["Tg0f", "Tg0j"]))
    }

    static func text(_ value: Double?, decimals: Bool = true) -> String {
        guard let value else { return "--" }
        return decimals ? String(format: "%.1f", value) : String(Int(value.rounded()))
    }

    var summary: String {
        "CPU \(Self.text(cpu)) °C   GPU \(Self.text(gpu)) °C"
    }
}

final class Sensor {
    private var connection: UInt32 = 0

    deinit { smc_close(connection) }

    func read(reconnect: Bool = false) -> Sample {
        if reconnect || connection == 0 {
            smc_close(connection)
            connection = smc_open()
        }
        let sample = Sample.measure(at: Date()) { key in
            Double(smc_read_celsius(connection, key))
        }
        if sample.cpu == nil && sample.gpu == nil {
            smc_close(connection)
            connection = 0
        }
        return sample
    }
}

struct History {
    private(set) var samples: [Sample] = []

    mutating func record(_ sample: Sample) {
        // A manual clock change must not leave future points on the chart.
        if let last = samples.last, sample.date < last.date { samples.removeAll() }
        samples.append(sample)
        let cutoff = sample.date.addingTimeInterval(-3600)
        while let oldest = samples.first, oldest.date < cutoff { samples.removeFirst() }
    }

    func recent(minutes: Int) -> ArraySlice<Sample> {
        guard let end = samples.last?.date else { return [] }
        let cutoff = end.addingTimeInterval(-Double(minutes * 60))
        return samples[...].drop(while: { $0.date < cutoff })
    }
}
