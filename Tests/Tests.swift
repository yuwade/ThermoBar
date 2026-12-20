import Foundation

@main
struct Tests {
    static func main() throws {
        let t = Date(timeIntervalSince1970: 1_704_124_799)
        let first = Sample.measure(at: t) { key in
            ["TCMb": 41.5, "Tp01": 90, "Tg0f": 38.25, "Tg0j": 40.25][key] ?? .nan
        }
        precondition(first.cpu == 41.5 && first.gpu == 39.25)
        let second = Sample.measure(at: t.addingTimeInterval(3)) { key in
            ["TCMb": 261.47, "Tp01": 6.70, "Tp05": 4.63, "Tp1t": 41, "Tp1l": 45,
             "Tg0f": 43, "Tg0j": -4][key] ?? .nan
        }
        precondition(second.cpu == 43 && second.gpu == 43)
        let offline = Sample.measure(at: t.addingTimeInterval(4)) { _ in .nan }
        precondition(offline.cpu == nil && offline.gpu == nil)
        precondition(offline.summary == "CPU -- °C   GPU -- °C")
        var history = History()
        for sample in [first, second, offline] { history.record(sample) }
        history.record(Sample(date: t.addingTimeInterval(304), cpu: 41, gpu: 39))
        precondition(history.recent(minutes: 5).count == 2)
        precondition(history.recent(minutes: 15).count == 4)
        history.record(Sample(date: t.addingTimeInterval(4000), cpu: 41, gpu: 39))
        precondition(history.samples.count == 1)
        history.record(first)
        precondition(history.samples.count == 1 && history.samples.first?.date == t)

        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let log = CSVLog(folder: folder)
        let zone = TimeZone(secondsFromGMT: 8 * 3600)!
        for sample in [first, second, offline] { try log.append(sample, timeZone: zone) }
        let files = try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
        precondition(files.count == 2, "Daily rotation: \(files)")
        let csv = try String(contentsOf: folder.appendingPathComponent(files[1]), encoding: .utf8)
        print(csv)
        let rows = csv.split(separator: "\n")
        precondition(rows.count == 3 && rows[0] == "timestamp,cpu_c,gpu_c")
        precondition(rows[1].hasSuffix("+08:00,43.0,43.0") && rows[2].hasSuffix(",,"))
        let sample = Sensor().read(reconnect: true)
        print("Sensor after reconnect: \(sample.summary)")
        print("ThermoBar tests passed.")
    }
}
