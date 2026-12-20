import SwiftUI

struct Panel: View {
    @ObservedObject var monitor: Monitor
    @AppStorage("rangeMinutes") private var minutes = 5
    @State private var folderError = false

    private let cpuColor = Color(nsColor: .systemOrange)
    private let gpuColor = Color(nsColor: .systemTeal)

    var body: some View {
        let samples = monitor.history.recent(minutes: minutes)
        VStack(spacing: 14) {
            HStack(spacing: 7) {
                Image(systemName: "thermometer.medium").font(.system(size: 15, weight: .semibold))
                Text("ThermoBar").font(.system(size: 15, weight: .semibold))
                Spacer()
                Text("Apple M2 Max").foregroundStyle(.secondary)
            }

            HStack(spacing: 0) {
                metric("CPU", cpuColor, samples, \.cpu)
                Divider().frame(height: 69)
                metric("GPU", gpuColor, samples, \.gpu).padding(.leading, 24)
            }
            .padding(.vertical, 2)

            HStack {
                Text("温度趋势").fontWeight(.medium)
                Spacer()
                Picker("时间范围", selection: $minutes) {
                    Text("5 分钟").tag(5)
                    Text("15 分钟").tag(15)
                    Text("1 小时").tag(60)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 205)
            }
            Trend(samples: samples, minutes: minutes, cpuColor: cpuColor, gpuColor: gpuColor)
                .frame(height: 110)

            if monitor.latest?.cpu == nil || monitor.latest?.gpu == nil {
                Label("部分传感器暂无有效读数", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.secondary)
            }

            Divider()
            HStack {
                Text("采样间隔")
                Spacer()
                Picker("采样间隔", selection: $monitor.interval) {
                    ForEach(Monitor.intervals, id: \.self) { seconds in
                        Text("\(seconds) 秒").tag(seconds)
                    }
                }
                .labelsHidden()
                .frame(width: 87)
            }
            HStack {
                Text("菜单栏双行显示")
                Spacer()
                Toggle("菜单栏双行显示", isOn: $monitor.compact)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .labelsHidden()
            }
            if let error = monitor.logError {
                Label("无法写入 CSV：\(error)", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if folderError {
                Text("无法打开记录目录").foregroundStyle(.red)
            }
            Divider()
            HStack(spacing: 12) {
                Button {
                    folderError = !NSWorkspace.shared.open(CSVLog.directory)
                } label: {
                    Label("打开记录", systemImage: "folder")
                }
                .help("在访达中查看每日 CSV")
                Spacer()
                if let date = monitor.latest?.date, monitor.logError == nil {
                    Text("已记录 \(date.formatted(date: .omitted, time: .standard))")
                        .font(.caption).monospacedDigit().foregroundStyle(.secondary)
                }
                Button { NSApp.terminate(nil) } label: {
                    Image(systemName: "power").frame(width: 20, height: 20)
                }
                .accessibilityLabel("退出 ThermoBar")
                .help("退出 ThermoBar")
            }
            .buttonStyle(.plain)
        }
        .padding(18)
        .frame(width: 350)
    }

    private func metric(_ name: String, _ color: Color, _ samples: ArraySlice<Sample>,
                        _ key: KeyPath<Sample, Double?>) -> some View {
        let maximum = samples.compactMap { $0[keyPath: key] }.max()
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 8, height: 8)
                Text(name).fontWeight(.semibold)
            }
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(Sample.text(monitor.latest?[keyPath: key]))
                    .font(.system(size: 30, weight: .medium, design: .rounded))
                    .monospacedDigit()
                Text("°C").font(.title3).foregroundStyle(.secondary)
            }
            Text("峰值 \(Sample.text(maximum)) °C")
                .font(.caption).monospacedDigit().foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

private struct Trend: View {
    let samples: ArraySlice<Sample>
    let minutes: Int
    let cpuColor: Color
    let gpuColor: Color

    var body: some View {
        Canvas { context, size in
            guard let end = samples.last?.date else { return }
            let values = samples.compactMap(\.cpu) + samples.compactMap(\.gpu)
            let bottom = floor(((values.min() ?? 30) - 2) / 5) * 5
            let step = max(5, ceil(((values.max() ?? 50) + 2 - bottom) / 10) * 5)
            let area = CGRect(x: 32, y: 7, width: size.width - 37, height: size.height - 31)
            func label(_ text: String, x: CGFloat, y: CGFloat, anchor: UnitPoint) {
                context.draw(Text(text).font(.system(size: 10)).foregroundColor(.secondary),
                             at: CGPoint(x: x, y: y), anchor: anchor)
            }
            for i in 0...2 {
                let y = area.maxY - CGFloat(i) * area.height / 2
                label("\(Int(bottom + step * Double(i)))°", x: area.minX - 7, y: y, anchor: .trailing)
                var grid = Path()
                grid.move(to: CGPoint(x: area.minX, y: y))
                grid.addLine(to: CGPoint(x: area.maxX, y: y))
                context.stroke(grid, with: .color(.secondary.opacity(0.25)),
                               style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
            label("\(minutes) 分钟前", x: area.minX, y: size.height, anchor: .bottomLeading)
            let time = end.formatted(date: .omitted, time: .standard)
            label(time, x: area.maxX, y: size.height, anchor: .bottomTrailing)
            func draw(_ key: KeyPath<Sample, Double?>, color: Color) {
                var path = Path()
                var previous: Date?
                var lastPoint: CGPoint?
                for sample in samples {
                    guard let value = sample[keyPath: key] else {
                        previous = nil
                        lastPoint = nil
                        continue
                    }
                    let x = 1 + sample.date.timeIntervalSince(end) / Double(minutes * 60)
                    let y = (value - bottom) / (2 * step)
                    let point = CGPoint(x: area.minX + x * area.width, y: area.maxY - y * area.height)
                    if let previous, sample.date.timeIntervalSince(previous) <= 75 {
                        path.addLine(to: point)
                    } else {
                        path.move(to: point)
                    }
                    previous = sample.date
                    lastPoint = point
                }
                context.stroke(path, with: .color(color),
                               style: StrokeStyle(lineWidth: 1.8, lineJoin: .round))
                if let lastPoint {
                    let dot = CGRect(x: lastPoint.x - 3, y: lastPoint.y - 3, width: 6, height: 6)
                    context.fill(Path(ellipseIn: dot), with: .color(color))
                }
            }
            draw(\.cpu, color: cpuColor)
            draw(\.gpu, color: gpuColor)
        }
        .accessibilityLabel("最近 \(minutes) 分钟温度趋势")
    }
}
