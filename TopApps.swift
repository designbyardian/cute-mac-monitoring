import AppKit

struct AppLoad {
    var name: String
    /// Share of the whole processor, so the numbers add up to the CPU row.
    var percent: Double
    /// Location of the app, or nil for a process that is not part of one.
    var bundlePath: String?

    /// Heaviest apps right now. Helper processes count toward the app that contains them.
    static func read(limit: Int = 3) -> [AppLoad] {
        guard let data = runTool("/bin/ps", ["-Axo", "pcpu=,comm="]), let text = String(data: data, encoding: .utf8) else { return [] }
        let cores = Double(ProcessInfo.processInfo.activeProcessorCount)
        var totals: [String: AppLoad] = [:]
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
            guard parts.count == 2, let load = Double(parts[0]) else { continue }
            let path = String(parts[1]), bundle = bundlePath(path), key = bundle ?? appName(path)
            totals[key, default: AppLoad(name: appName(path), percent: 0, bundlePath: bundle)].percent += load / cores
        }
        return totals.values
            .filter { $0.percent >= 0.5 }
            .sorted { $0.percent > $1.percent }
            .prefix(limit).map { $0 }
    }

    private static func bundlePath(_ path: String) -> String? {
        let parts = path.trimmingCharacters(in: .whitespaces).components(separatedBy: "/")
        guard let end = parts.firstIndex(where: { $0.hasSuffix(".app") }) else { return nil }
        return parts[...end].joined(separator: "/")
    }

    /// The running app, if it is one the user can safely close. Parts of macOS are left out.
    var closable: NSRunningApplication? {
        guard let bundlePath else { return nil }
        return NSWorkspace.shared.runningApplications.first {
            $0.bundleURL?.path == bundlePath && $0.activationPolicy != .prohibited && $0 != .current
                && !bundlePath.hasPrefix("/System/Library/") && $0.bundleIdentifier != "com.apple.finder"
        }
    }

    static func appName(_ path: String) -> String {
        let parts = path.trimmingCharacters(in: .whitespaces).split(separator: "/")
        if let app = parts.first(where: { $0.hasSuffix(".app") }) { return String(app.dropLast(4)) }
        return parts.last.map(String.init) ?? path
    }

    var text: String { "\(name) \(Int(percent.rounded()))%" }
}

/// Middle strip of the expanded card: what is keeping the processor busy.
final class CauseStrip: NSObject, CALayerDelegate {
    static let size = CGSize(width: 356, height: 76)
    let layer = CALayer()
    /// Nil until the first reading.
    private(set) var apps: [AppLoad]?

    /// The row under the mouse, if its app can be closed.
    private(set) var hovered: Int?

    /// The row at a point in this strip.
    func row(at point: CGPoint) -> Int? {
        guard Appearance.shared.shows(.apps), let apps, (8...352).contains(point.x), point.y >= 21 else { return nil }
        let index = Int((point.y - 21) / 17)
        return apps.indices.contains(index) ? index : nil
    }

    func hover(_ row: Int?) {
        guard row != hovered else { return }
        hovered = row
        layer.setNeedsDisplay()
    }

    override init() {
        super.init()
        layer.bounds = CGRect(origin: .zero, size: CauseStrip.size)
        layer.anchorPoint = .zero
        layer.delegate = self
    }

    func action(for layer: CALayer, forKey event: String) -> CAAction? { NSNull() }

    func update(_ new: [AppLoad]) {
        apps = new
        layer.setNeedsDisplay()
    }

    func draw(_ layer: CALayer, in context: CGContext) {
        guard Appearance.shared.shows(.apps) else { return }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        let left: CGFloat = 14, right = CauseStrip.size.width - 12
        NSColor.hairline.setFill()
        NSRect(x: left, y: 0, width: right - left, height: 1).fill()
        tr("Paling membebani CPU", "Using the most CPU").draw(at: NSPoint(x: left, y: 7), withAttributes: [
            .font: NSFont.systemFont(ofSize: 10.5, weight: .medium), .foregroundColor: NSColor.dimLabel,
        ])
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byTruncatingTail
        if let apps, apps.isEmpty {
            tr("Tidak ada yang berat", "Nothing heavy").draw(at: NSPoint(x: left, y: 21), withAttributes: [
                .font: NSFont.systemFont(ofSize: 12, weight: .medium), .foregroundColor: NSColor.ink,
            ])
        }
        for (index, app) in (apps ?? []).enumerated() {
            let y = 21 + CGFloat(index) * 17
            if index == hovered {
                (Palette.light ? NSColor(white: 1, alpha: 0.75) : NSColor(white: 0, alpha: 0.55)).setFill()
                let row = NSBezierPath(roundedRect: NSRect(x: 8, y: y - 0.5, width: 344, height: 17), xRadius: 5, yRadius: 5)
                row.fill()
                NSColor.ink.withAlphaComponent(0.45).setStroke()
                row.stroke()
            }
            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium),
                .foregroundColor: NSColor.ink, .paragraphStyle: style,
            ]
            // Long names end before the illustration begins.
            app.name.draw(in: NSRect(x: left, y: y, width: 114, height: 16), withAttributes: attributes)
            let value = "\(Int(app.percent.rounded()))%"
            value.draw(at: NSPoint(x: right - value.size(withAttributes: attributes).width, y: y), withAttributes: attributes)
        }
    }
}
