import AppKit

func runTool(_ tool: String, _ arguments: [String]) -> Data? {
    let process = Process(), output = Pipe()
    process.executableURL = URL(fileURLWithPath: tool)
    process.arguments = arguments
    // Keeps decimal points as points whatever the system language is.
    process.environment = ["LC_ALL": "C"]
    process.standardOutput = output
    process.standardError = FileHandle.nullDevice
    guard (try? process.run()) != nil else { return nil }
    let data = output.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    return process.terminationStatus == 0 ? data : nil
}

/// Slow-changing condition of the battery and the internal SSD.
struct Health {
    var batteryCapacity: Int?
    var batteryCycles: Int?
    var batteryNeedsService = false
    var ssdLife: Int?
    var ssdFailing = false
    var freeBytes: Int64?

    /// Runs system tools and takes about a second, so call it off the main thread.
    static func read() -> Health {
        var health = Health()

        // Same source as System Settings > Battery, so the numbers match.
        if let data = runTool("/usr/sbin/system_profiler", ["SPPowerDataType", "-json"]),
           let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let items = root["SPPowerDataType"] as? [[String: Any]],
           let info = items.lazy.compactMap({ $0["sppower_battery_health_info"] as? [String: Any] }).first {
            health.batteryCycles = info["sppower_battery_cycle_count"] as? Int
            health.batteryCapacity = (info["sppower_battery_health_maximum_capacity"] as? String)
                .flatMap { Int($0.filter(\.isNumber)) }
            if let condition = info["sppower_battery_health"] as? String {
                health.batteryNeedsService = !["Good", "Normal"].contains(condition)
            }
        }

        if let data = runTool("/usr/sbin/diskutil", ["info", "-plist", "disk0"]),
           let info = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] {
            health.ssdFailing = (info["SMARTStatus"] as? String) == "Failing"
            let smart = info["SMARTDeviceSpecificKeysMayVaryNotGuaranteed"] as? [String: Any]
            health.ssdLife = (smart?["PERCENTAGE_USED"] as? Int).map { max(0, 100 - $0) }
        }

        let home = URL(fileURLWithPath: NSHomeDirectory())
        health.freeBytes = try? home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
            .volumeAvailableCapacityForImportantUsage
        return health
    }

    var batteryText: String {
        guard let batteryCapacity else { return "–" }
        if batteryNeedsService { return tr("\(batteryCapacity)% · perlu servis", "\(batteryCapacity)% · needs service") }
        return "\(batteryCapacity)%" + (batteryCycles.map { tr(" · \($0) siklus", " · \($0) cycles") } ?? "")
    }

    var ssdText: String {
        let free = freeBytes.map { tr("sisa \($0 / 1_000_000_000) GB", "\($0 / 1_000_000_000) GB free") }
        let state = ssdFailing ? tr("bermasalah", "failing") : ssdLife.map { "\($0)%" }
        return state == nil && free == nil ? "–" : [state, free].compactMap { $0 }.joined(separator: " · ")
    }

    // Apple treats a battery below 80% of its original capacity as worn.
    var batteryColor: NSColor { batteryNeedsService ? .alertRed : (batteryCapacity ?? 100) < 80 ? .alertOrange : .ink }
    var ssdColor: NSColor { ssdFailing ? .alertRed : (ssdLife ?? 100) < 20 ? .alertOrange : .ink }
}

/// Bottom strip of the expanded card: up to two rows of three.
final class HealthStrip: NSObject, CALayerDelegate {
    static let rowHeight: CGFloat = 42
    static let size = CGSize(width: 382, height: rowHeight * 2)
    let layer = CALayer()
    private(set) var health = Health()
    private var sample = Sample()
    /// From the slower sources; the quick ones come with each sample.
    private var slowAccessories: [Accessory] = []
    private var accessories: [Accessory] { Accessory.merge(sample.accessories, slowAccessories) }

    override init() {
        super.init()
        layer.bounds = CGRect(origin: .zero, size: HealthStrip.size)
        layer.anchorPoint = .zero
        layer.delegate = self
    }

    func action(for layer: CALayer, forKey event: String) -> CAAction? { NSNull() }

    func update(_ new: Health) {
        health = new
        layer.setNeedsDisplay()
    }

    func update(_ new: Sample) {
        sample = new
        layer.setNeedsDisplay()
    }

    func update(_ new: [Accessory]) {
        slowAccessories = new
        layer.setNeedsDisplay()
    }

    /// What was chosen and exists on this Mac right now. A headset or mouse joins once it is connected.
    private var items: [Metric] {
        let items = Metric.strip.filter { metric in
            guard Appearance.shared.shows(metric) else { return false }
            switch metric {
            case .fan: return sample.fan != nil
            case .batteryTime: return sample.battery != nil
            case .accessories: return !accessories.isEmpty
            default: return true
            }
        }
        guard HealthStrip.columns(items.count) == 3 else { return items }
        // The last of three columns is the narrowest, so the shortest value of each row goes there.
        func width(_ metric: Metric) -> Int { [.ssd: 1, .network: 2][metric] ?? 0 }
        return stride(from: 0, to: items.count, by: 3).flatMap { start -> [Metric] in
            var row = Array(items[start..<min(start + 3, items.count)])
            guard row.count == 3, let shortest = row.indices.reversed().min(by: { width(row[$0]) < width(row[$1]) }) else { return row }
            row.append(row.remove(at: shortest))
            return row
        }
    }

    /// Four make two even rows; anything else fills rows of three.
    private static func columns(_ count: Int) -> Int { count == 4 ? 2 : 3 }

    var rows: Int { let columns = HealthStrip.columns(items.count); return (items.count + columns - 1) / columns }

    var summary: String {
        items.map { let (_, title, value, _) = content($0); return "\(title) \(value)" }.joined(separator: ", ")
    }

    func draw(_ layer: CALayer, in context: CGContext) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        let items = items, count = HealthStrip.columns(items.count), end = HealthStrip.size.width - 4
        // With three, the second column lines up with the CPU / GPU / RAM labels above.
        let columns: [CGFloat] = count == 2 ? [14, 196, end] : [14, Cat.size.width + 12, 270, end]
        for (index, item) in items.enumerated() {
            let y = CGFloat(index / count) * HealthStrip.rowHeight, column = index % count
            if column == 0 {
                NSColor.hairline.setFill()
                NSRect(x: 14, y: y, width: 330, height: 1).fill()
            }
            let (symbol, title, value, color) = content(item)
            drawColumn(symbol, title, value, color, x: columns[column], y: y, width: columns[column + 1] - columns[column] - 4)
        }
    }

    private func content(_ item: Metric) -> (symbol: String, title: String, value: String, color: NSColor) {
        switch item {
        case .battery: return ("heart", tr("Kesehatan baterai", "Battery health"), health.batteryText, health.batteryColor)
        case .ssd: return ("internaldrive", tr("Kesehatan SSD", "SSD health"), health.ssdText, health.ssdColor)
        case .fan:
            guard let fan = sample.fan else { return ("fanblades", tr("Kipas", "Fan"), "–", .ink) }
            return ("fanblades", fan.atMaximum ? tr("Kipas (maks)", "Fan (max)") : tr("Kipas", "Fan"), fan.text, fan.atMaximum ? .alertOrange : .ink)
        case .batteryTime:
            guard let battery = sample.battery else { return ("battery.0percent", tr("Sisa baterai", "Battery left"), "–", .ink) }
            return (battery.symbol, battery.timeTitle, battery.timeText, battery.isLow ? .alertRed : .ink)
        case .network: return ("arrow.up.arrow.down", tr("Internet per detik", "Internet per second"), sample.network?.text ?? "–", .ink)
        default:
            // The emptiest come first; two fit.
            let shown = accessories.prefix(2)
            guard let lowest = shown.first else { return ("headphones", tr("Perangkat", "Device"), tr("Tidak ada", "None"), .ink) }
            return (lowest.symbol, shown.map(\.title).joined(separator: " · "), shown.map { "\($0.level)%" }.joined(separator: " · "), lowest.level <= 20 ? .alertOrange : .ink)
        }
    }

    private func drawColumn(_ symbol: String, _ title: String, _ value: String, _ color: NSColor, x: CGFloat, y: CGFloat, width: CGFloat) {
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byTruncatingTail
        var left: CGFloat = 0
        let look = NSImage.SymbolConfiguration(pointSize: 9.5, weight: .semibold).applying(.init(paletteColors: [.dimLabel]))
        if let icon = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?.withSymbolConfiguration(look) {
            icon.draw(in: NSRect(x: x, y: y + 14 - icon.size.height / 2, width: icon.size.width, height: icon.size.height),
                      from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            left = icon.size.width + 3
        }
        /// A slightly smaller size where the full one would be cut off.
        func draw(_ text: String, _ size: CGFloat, _ color: NSColor, in rect: NSRect, digits: Bool) {
            func font(_ size: CGFloat) -> NSFont { digits ? .monospacedDigitSystemFont(ofSize: size, weight: .medium) : .systemFont(ofSize: size, weight: .medium) }
            let needed = text.size(withAttributes: [.font: font(size)]).width
            let fitted = needed > rect.width ? max(size * 0.88, size * (rect.width - 0.5) / needed) : size
            text.draw(in: rect, withAttributes: [.font: font(fitted), .foregroundColor: color, .paragraphStyle: style])
        }
        draw(title, 10.5, .dimLabel, in: NSRect(x: x + left, y: y + 7, width: width - left, height: 14), digits: false)
        draw(value, 12, color, in: NSRect(x: x, y: y + 21, width: width, height: 16), digits: true)
    }
}
