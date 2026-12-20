import Foundation

struct CSVLog {
    static var directory: URL {
        URL.applicationSupportDirectory.appending(path: "ThermoBar/Records", directoryHint: .isDirectory)
    }

    let folder: URL

    func append(_ sample: Sample, timeZone: TimeZone = .current) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: folder, withIntermediateDirectories: true,
                               attributes: [.posixPermissions: 0o700])
        let timestamp = sample.date.ISO8601Format(.iso8601(timeZone: timeZone)
            .year().month().day().time(includingFractionalSeconds: true).timeZone(separator: .colon))
        let url = folder.appendingPathComponent("\(timestamp.prefix(10)).csv")
        if !fm.fileExists(atPath: url.path) {
            try Data("timestamp,cpu_c,gpu_c\n".utf8).write(to: url, options: .withoutOverwriting)
        }
        func column(_ value: Double?) -> String {
            value == nil ? "" : Sample.text(value)
        }
        let row = "\(timestamp),\(column(sample.cpu)),\(column(sample.gpu))\n"
        let handle = try FileHandle(forWritingTo: url)
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(row.utf8))
    }
}

actor Recorder {
    private let sensor = Sensor()
    private let log = CSVLog(folder: CSVLog.directory)

    func capture(reconnect: Bool) -> (sample: Sample, error: String?) {
        let sample = sensor.read(reconnect: reconnect)
        do {
            try log.append(sample)
            return (sample, nil)
        } catch {
            return (sample, error.localizedDescription)
        }
    }
}
