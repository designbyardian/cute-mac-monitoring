import AppKit

/// The full readout: usage graphs, temperatures and memory.
final class Details: NSObject, CALayerDelegate {
    static let size = NSSize(width: 232, height: 102)
    private let historyLength = 60
    private let ramTotal = Double(ProcessInfo.processInfo.physicalMemory)
    private var sample = Sample()
    private var cpuHistory: [Double] = []
    private var gpuHistory: [Double] = []

    let layer = CALayer()

    override init() {
        super.init()
        layer.bounds = CGRect(origin: .zero, size: Details.size)
        layer.anchorPoint = .zero
        layer.delegate = self
        layer.needsDisplayOnBoundsChange = false
    }

    // No implicit fade each time the numbers change.
    func action(for layer: CALayer, forKey event: String) -> CAAction? { NSNull() }

    private static var dim: NSColor { .dimLabel }
    private static var track: NSColor { .ink.withAlphaComponent(0.22) }

    func update(_ new: Sample) {
        sample = new
        if let cpu = new.cpu { cpuHistory = Array((cpuHistory + [cpu]).suffix(historyLength)) }
        if let gpu = new.gpu { gpuHistory = Array((gpuHistory + [gpu]).suffix(historyLength)) }
        layer.setNeedsDisplay()
    }

    var summary: String {
        "CPU \(percent(sample.cpu)) \(degrees(sample.cpuTemp)), GPU \(percent(sample.gpu)) \(degrees(sample.gpuTemp)), RAM \(ramText())"
    }

    func draw(_ layer: CALayer, in context: CGContext) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        let rows = [Metric.cpu, .gpu, .ram].filter(Appearance.shared.shows)
        for (index, metric) in rows.enumerated() {
            // The rows that are left stay centered next to the cat.
            let y = (Details.size.height - CGFloat(rows.count) * 28 + 6) / 2 + CGFloat(index) * 28
            switch metric {
            case .cpu: drawRow(y, "CPU", cpuHistory, .cpuGraph, sample.cpu, sample.cpuTemp)
            case .gpu: drawRow(y, "GPU", gpuHistory, .gpuGraph, sample.gpu, sample.gpuTemp)
            default: drawRam(y)
            }
        }
    }

    private func drawRam(_ y: CGFloat) {
        drawText("RAM", x: 12, y: y, width: 34, color: Details.dim, align: .left)
        let track = NSRect(x: 48, y: y + 8, width: 84, height: 6)
        Details.track.setFill()
        NSBezierPath(roundedRect: track, xRadius: 3, yRadius: 3).fill()
        if let used = sample.ramUsed {
            var fill = track
            fill.size.width = max(6, track.width * min(1, used / ramTotal))
            Details.dim.setFill()
            NSBezierPath(roundedRect: fill, xRadius: 3, yRadius: 3).fill()
        }
        drawText(ramText(), x: 134, y: y, width: 86, color: .ink, align: .right)
    }

    private func drawRow(_ y: CGFloat, _ label: String, _ history: [Double], _ color: NSColor, _ usage: Double?, _ temp: Double?) {
        drawText(label, x: 12, y: y, width: 34, color: Details.dim, align: .left)
        drawGraph(history, in: NSRect(x: 48, y: y, width: 84, height: 22), color: color)
        drawText(percent(usage), x: 134, y: y, width: 44, color: .ink, align: .right)
        drawText(degrees(temp), x: 180, y: y, width: 40, color: temperatureColor(temp), align: .right)
    }

    private func drawGraph(_ values: [Double], in rect: NSRect, color: NSColor) {
        Details.track.setFill()
        NSRect(x: rect.minX, y: rect.maxY - 1, width: rect.width, height: 1).fill()
        guard values.count > 1 else { return }
        let step = rect.width / CGFloat(historyLength - 1)
        let startX = rect.maxX - step * CGFloat(values.count - 1)
        let line = NSBezierPath()
        for (i, value) in values.enumerated() {
            let point = NSPoint(x: startX + step * CGFloat(i),
                                y: rect.maxY - 1 - (rect.height - 2) * CGFloat(min(100, max(0, value)) / 100))
            i == 0 ? line.move(to: point) : line.line(to: point)
        }
        let area = line.copy() as! NSBezierPath
        area.line(to: NSPoint(x: rect.maxX, y: rect.maxY))
        area.line(to: NSPoint(x: startX, y: rect.maxY))
        area.close()
        color.withAlphaComponent(0.25).setFill()
        area.fill()
        color.setStroke()
        line.lineWidth = 1.5
        line.lineJoinStyle = .round
        line.stroke()
    }

    private func drawText(_ text: String, x: CGFloat, y: CGFloat, width: CGFloat, color: NSColor, align: NSTextAlignment) {
        let style = NSMutableParagraphStyle()
        style.alignment = align
        text.draw(in: NSRect(x: x, y: y + 3, width: width, height: 18), withAttributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium),
            .foregroundColor: color, .paragraphStyle: style,
        ])
    }

    private func percent(_ value: Double?) -> String { value.map { "\(Int($0.rounded()))%" } ?? "–" }
    private func ramText() -> String {
        guard let used = sample.ramUsed else { return "–" }
        let gb = 1_073_741_824.0
        return String(format: "%.1f/%.0f GB", used / gb, ramTotal / gb)
    }
}

private func degrees(_ value: Double?) -> String { value.map { "\(Int($0.rounded()))°" } ?? "–" }

private func temperatureColor(_ value: Double?) -> NSColor {
    let shown = (value ?? 0).rounded()
    return shown >= 95 ? .alertRed : shown >= 80 ? .alertOrange : .ink
}

/// The compact readout: two values side by side, each with its icon.
final class CompactReadout: NSObject, CALayerDelegate {
    static let size = CGSize(width: 84, height: 16)
    let layer = CALayer()
    private var sample = Sample()
    private var iconColor: NSColor { .dimLabel }

    override init() {
        super.init()
        layer.bounds = CGRect(origin: .zero, size: CompactReadout.size)
        layer.delegate = self
    }

    func action(for layer: CALayer, forKey event: String) -> CAAction? { NSNull() }

    func update(_ new: Sample) {
        sample = new
        layer.setNeedsDisplay()
    }

    func draw(_ layer: CALayer, in context: CGContext) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        let items = [Appearance.shared.left, Appearance.shared.right].filter { $0 != .none }
        for (index, item) in items.enumerated() {
            drawItem(item, centerX: items.count == 1 ? 42 : index == 0 ? 21.5 : 63)
        }
    }

    private func drawItem(_ item: CompactItem, centerX: CGFloat) {
        func usage(_ value: Double?) -> String { value.map { "\(Int($0.rounded()))%" } ?? "–" }
        let value: String, color: NSColor, icon: (NSRect) -> Void
        switch item {
        case .cpuTemp: (value, color, icon) = (degrees(sample.cpuTemp), temperatureColor(sample.cpuTemp), drawChip)
        case .gpuTemp: (value, color, icon) = (degrees(sample.gpuTemp), temperatureColor(sample.gpuTemp), drawGraphicsCard)
        case .cpuUse: (value, color, icon) = (usage(sample.cpu), .ink, drawChip)
        case .gpuUse: (value, color, icon) = (usage(sample.gpu), .ink, drawGraphicsCard)
        case .ram:
            let total = Double(ProcessInfo.processInfo.physicalMemory)
            (value, color, icon) = (usage(sample.ramUsed.map { $0 / total * 100 }), .ink, drawMemory)
        case .battery:
            (value, color, icon) = (usage(sample.battery.map { Double($0.level) }), sample.battery?.isLow == true ? .alertRed : .ink, drawBattery)
        case .none: return
        }
        // Percentages are wider than degrees and need a smaller size to stay in half the card.
        let text = NSAttributedString(string: value, attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: value.hasSuffix("%") ? (value.count > 3 ? 8.5 : 10) : 11, weight: .semibold),
            .foregroundColor: color,
        ])
        let iconSize = NSSize(width: 12, height: 12), gap: CGFloat = 2, textSize = text.size()
        let left = centerX - (iconSize.width + gap + textSize.width) / 2
        icon(NSRect(x: left, y: (CompactReadout.size.height - iconSize.height) / 2, width: iconSize.width, height: iconSize.height))
        text.draw(at: NSPoint(x: left + iconSize.width + gap, y: (CompactReadout.size.height - textSize.height) / 2))
    }

    /// Memory module: a flat board with chips on it and contacts below.
    private func drawMemory(_ rect: NSRect) {
        iconColor.set()
        let board = NSBezierPath(rect: NSRect(x: rect.minX + 0.5, y: rect.minY + 2.5, width: 11, height: 5.5))
        board.lineWidth = 1
        board.stroke()
        for x in [CGFloat(2.25), 5, 7.75] { NSRect(x: rect.minX + x, y: rect.minY + 4, width: 1.75, height: 2.5).fill() }
        for x in [CGFloat(1.5), 3.75, 6, 8.25] { NSRect(x: rect.minX + x, y: rect.minY + 9, width: 1.25, height: 1.5).fill() }
    }

    private func drawBattery(_ rect: NSRect) {
        iconColor.set()
        let shell = NSBezierPath(roundedRect: NSRect(x: rect.minX + 0.5, y: rect.minY + 3, width: 9.5, height: 6), xRadius: 1.5, yRadius: 1.5)
        shell.lineWidth = 1
        shell.stroke()
        NSRect(x: rect.minX + 10.75, y: rect.minY + 5, width: 1, height: 2).fill()
        let level = CGFloat(sample.battery?.level ?? 0) / 100
        NSRect(x: rect.minX + 2, y: rect.minY + 4.5, width: 6.5 * level, height: 3).fill()
    }

    /// Processor: a square chip with pins on all sides.
    private func drawChip(_ rect: NSRect) {
        iconColor.set()
        let body = rect.insetBy(dx: 2.5, dy: 2.5)
        let outline = NSBezierPath(roundedRect: body, xRadius: 1.2, yRadius: 1.2)
        outline.lineWidth = 1
        outline.stroke()
        rect.insetBy(dx: 4.75, dy: 4.75).fill()
        for offset in [CGFloat(-2), 0, 2] {
            NSRect(x: rect.midX + offset - 0.4, y: rect.minY + 0.25, width: 0.8, height: 1.75).fill()
            NSRect(x: rect.midX + offset - 0.4, y: rect.maxY - 2, width: 0.8, height: 1.75).fill()
            NSRect(x: rect.minX + 0.25, y: rect.midY + offset - 0.4, width: 1.75, height: 0.8).fill()
            NSRect(x: rect.maxX - 2, y: rect.midY + offset - 0.4, width: 1.75, height: 0.8).fill()
        }
    }

    /// Graphics card: bracket on the left, a wide board with a fan, and the slot connector below.
    private func drawGraphicsCard(_ rect: NSRect) {
        iconColor.set()
        NSRect(x: rect.minX, y: rect.minY + 1.5, width: 1, height: 9.5).fill()
        let board = NSBezierPath(roundedRect: NSRect(x: rect.minX + 1.5, y: rect.minY + 2.5, width: 10, height: 6.5), xRadius: 1, yRadius: 1)
        board.lineWidth = 1
        board.stroke()
        let fan = NSBezierPath(ovalIn: NSRect(x: rect.minX + 4.5, y: rect.minY + 3.75, width: 4, height: 4))
        fan.lineWidth = 1
        fan.stroke()
        NSRect(x: rect.minX + 3.5, y: rect.minY + 9.5, width: 5, height: 1.25).fill()
    }
}

private final class CardButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Docked to the right screen edge. Compact: cat and two values. Expanded on hover, or always when pinned: everything.
final class WidgetView: NSView {
    private static let compact = CGSize(width: 84, height: 88)
    /// With both rows of the bottom strip.
    private static let full = CGSize(width: Scene.size.width, height: Scene.size.height + HealthStrip.rowHeight)
    /// Transparent space around the card for its shadow.
    private static let margin: CGFloat = 18
    static let windowSize = NSSize(width: full.width + margin, height: full.height + margin * 2)
    private static let pinnedKey = "detailPinned"

    private(set) var expanded = false
    private(set) var pinned = UserDefaults.standard.bool(forKey: WidgetView.pinnedKey)
    var onDrag: ((NSPoint) -> Void)?
    var onDragEnd: (() -> Void)?
    var onExpand: (() -> Void)?
    var onSettings: (() -> Void)?

    private let cat: Cat
    private let details = Details()
    private let scene = Scene()
    private let backdrop = CALayer()
    private let card = CALayer()
    private let temps = CompactReadout()
    private let causeStrip = CauseStrip()
    private let healthStrip = HealthStrip()
    private let pinButton = CardButton()
    private let settingsButton = CardButton()
    private let pinItem = NSMenuItem(title: tr("Selalu tampilkan detail", "Always show details"), action: #selector(togglePin), keyEquivalent: "")
    private var pendingChange: DispatchWorkItem?
    private var dragging = false
    private var menuOpen = false
    private var pressPoint = NSPoint.zero
    private var lastLook = Date.distantPast
    private let closeMenu = NSMenu()
    private var forcedOpen = false
    /// Set while the settings window is open, so each choice is visible right away.
    private var previewing: Bool?
    private var dragOffset: CGFloat = 0

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    init() {
        cat = Cat(Appearance.shared.character)
        super.init(frame: NSRect(origin: .zero, size: WidgetView.windowSize))
        wantsLayer = true
        buildCard()
        buildPin()
        buildMenu()
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel("Cute Mac Monitoring")
        expanded = pinned
        layoutCard(animated: false)
        showPinState()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func update(_ sample: Sample) {
        details.update(sample)
        cat.update(sample)
        scene.react(to: cat.pose)
        changeStrip { healthStrip.update(sample) }
        temps.update(sample)
        setAccessibilityValue("\(details.summary). \(Appearance.shared.character.name): \(cat.pose.label). "
            + healthStrip.summary)
        // Safety net in case the system skipped a mouse event.
        if pendingChange == nil { followMouse() }
    }

    func update(_ health: Health) { healthStrip.update(health) }

    func update(_ accessories: [Accessory]) { changeStrip { healthStrip.update(accessories) } }

    /// The card grows or shrinks when a change adds or removes a row.
    private func changeStrip(_ change: () -> Void) {
        let rows = healthStrip.rows
        change()
        if expanded, healthStrip.rows != rows { layoutCard(animated: true); updateTrackingAreas() }
    }

    func update(_ apps: [AppLoad]) {
        // The list holds still under the mouse, so a click always lands on the app that was aimed at.
        if causeStrip.hovered == nil, !menuOpen { causeStrip.update(apps) }
    }

    // MARK: Appearance

    /// The card is only as tall as the rows left in the bottom strip.
    private var openSize: CGSize {
        CGSize(width: WidgetView.full.width, height: WidgetView.full.height - CGFloat(2 - healthStrip.rows) * HealthStrip.rowHeight)
    }

    func apply(_ change: Appearance.Change) {
        switch change {
        case .theme:
            scene.load(Appearance.shared.theme, animated: true)
            backdrop.backgroundColor = scene.ground.cgColor
            settingsButton.contentTintColor = .dimLabel
            showPinState()
            [details.layer, causeStrip.layer, healthStrip.layer, temps.layer].forEach { $0.setNeedsDisplay() }
        case .metrics:
            [details.layer, causeStrip.layer, healthStrip.layer].forEach { $0.setNeedsDisplay() }
            if Appearance.shared.shows(.apps) { onExpand?() }
        case .compact:
            temps.layer.setNeedsDisplay()
        case .character:
            cat.become(Appearance.shared.character)
        }
        if previewing != nil { preview(open: change != .compact) }
        if expanded { layoutCard(animated: true); updateTrackingAreas() }
    }

    /// Holds the card open or compact until called with nil.
    func preview(open: Bool?) {
        previewing = open
        followMouse()
    }

    @objc private func openSettings() { onSettings?() }

    /// Opens the details for ten seconds, whatever the mouse does.
    func showBriefly() {
        forcedOpen = true
        setExpanded(true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in
            self?.forcedOpen = false
            self?.followMouse()
        }
    }

    // MARK: Building

    private func buildCard() {
        for item in [backdrop, card] {
            item.anchorPoint = CGPoint(x: 1, y: 0.5)
            item.position = CGPoint(x: bounds.maxX, y: bounds.midY)
            item.cornerRadius = 14
            item.maskedCorners = [.layerMinXMinYCorner, .layerMinXMaxYCorner]
            layer!.addSublayer(item)
        }
        backdrop.backgroundColor = scene.ground.cgColor
        backdrop.shadowColor = NSColor.black.cgColor
        backdrop.shadowOpacity = 0.4
        backdrop.shadowRadius = 8
        backdrop.shadowOffset = .zero
        card.masksToBounds = true

        card.addSublayer(scene.layer)
        scene.scrim.frame = CGRect(x: 0, y: 56, width: WidgetView.compact.width, height: 32)
        card.addSublayer(scene.scrim)
        // Everything is placed from the card's left edge, so content slides out together with it.
        details.layer.position = CGPoint(x: Cat.size.width, y: 0)
        card.addSublayer(details.layer)
        causeStrip.layer.position = CGPoint(x: 0, y: Details.size.height)
        card.addSublayer(causeStrip.layer)
        healthStrip.layer.position = CGPoint(x: 0, y: Details.size.height + CauseStrip.size.height)
        card.addSublayer(healthStrip.layer)
        card.addSublayer(cat.root)

        temps.layer.position = CGPoint(x: WidgetView.compact.width / 2, y: 75)
        card.addSublayer(temps.layer)
    }

    private func buildPin() {
        for (button, action) in [(pinButton, #selector(togglePin)), (settingsButton, #selector(openSettings))] {
            button.isBordered = false
            button.imagePosition = .imageOnly
            button.target = self
            button.action = action
            addSubview(button)
            button.layer?.zPosition = 1
        }
        let hint = tr("Karakter, tema, dan data", "Character, theme and data")
        settingsButton.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: hint)?
            .withSymbolConfiguration(.init(pointSize: 13, weight: .medium))
        settingsButton.contentTintColor = .dimLabel
        settingsButton.toolTip = hint
    }

    private func buildMenu() {
        let menu = NSMenu()
        pinItem.target = self
        let settings = NSMenuItem(title: tr("Karakter, tema, dan data…", "Character, theme and data…"), action: #selector(openSettings), keyEquivalent: "")
        settings.target = self
        menu.addItem(settings)
        menu.addItem(pinItem)
        menu.addItem(.separator())
        let closeItem = NSMenuItem(title: tr("Tutup app yang berat", "Quit a heavy app"), action: nil, keyEquivalent: "")
        closeMenu.delegate = self
        closeItem.submenu = closeMenu
        menu.addItem(closeItem)
        let petItem = NSMenuItem(title: tr("Elus", "Pet"), action: #selector(petCat), keyEquivalent: "")
        petItem.target = self
        menu.addItem(petItem)
        menu.addItem(.separator())
        menu.addItem(withTitle: tr("Tutup Cute Mac Monitoring", "Quit Cute Mac Monitoring"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        self.menu = menu
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        let scale = window?.backingScaleFactor ?? 2
        func apply(_ target: CALayer) {
            target.contentsScale = scale
            target.sublayers?.forEach(apply)
            if let mask = target.mask { apply(mask) }
        }
        apply(backdrop)
        apply(card)
        details.layer.setNeedsDisplay()
        temps.layer.setNeedsDisplay()
        causeStrip.layer.setNeedsDisplay()
        healthStrip.layer.setNeedsDisplay()
    }

    // MARK: Pinning

    @objc func togglePin() {
        pinned.toggle()
        UserDefaults.standard.set(pinned, forKey: WidgetView.pinnedKey)
        showPinState()
        if pinned { setExpanded(true) } else { followMouse() }
    }

    private func showPinState() {
        let name = pinned ? "pin.fill" : "pin"
        let hint = pinned ? tr("Lepas pin: detail menutup sendiri", "Unpin: details close by themselves") : tr("Pin: detail selalu terbuka", "Pin: keep details open")
        pinButton.image = NSImage(systemSymbolName: name, accessibilityDescription: hint)?
            .withSymbolConfiguration(.init(pointSize: 13, weight: .medium))
        pinButton.contentTintColor = pinned ? .ink : .dimLabel
        pinButton.toolTip = hint
        pinItem.state = pinned ? .on : .off
    }

    // MARK: Hover

    private var cardRect: NSRect {
        let size = expanded ? openSize : WidgetView.compact
        return NSRect(x: bounds.maxX - size.width, y: bounds.midY - size.height / 2, width: size.width, height: size.height)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.filter { $0.owner === self }.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: cardRect, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways], owner: self))
    }

    override func mouseEntered(with event: NSEvent) {
        followMouse()
        lookAtMouse()
    }
    override func mouseExited(with event: NSEvent) {
        if !mouseInside { cat.look(x: 0, y: 0) }
        setHover(nil)
        followMouse()
    }

    override func mouseMoved(with event: NSEvent) {
        lookAtMouse()
        let point = convert(event.locationInWindow, from: nil)
        if onHead(point) { cat.stroke(at: point) }
        let row = appRow(at: point)
        setHover(row.flatMap { causeStrip.apps?[$0].closable == nil ? nil : $0 })
    }

    private func setHover(_ row: Int?) {
        guard row != causeStrip.hovered else { return }
        causeStrip.hover(row)
        toolTip = row.flatMap { causeStrip.apps?[$0].name }.map { tr("Klik untuk pilihan menutup \($0)", "Click for ways to quit \($0)") }
    }

    private func appRow(at point: NSPoint) -> Int? {
        guard expanded else { return nil }
        return causeStrip.row(at: CGPoint(x: point.x - cardRect.minX, y: point.y - cardRect.minY - Details.size.height))
    }

    private var mouseInside: Bool {
        guard let window else { return false }
        return NSMouseInRect(convert(window.mouseLocationOutsideOfEventStream, from: nil), cardRect, isFlipped)
    }

    private var shouldBeOpen: Bool { previewing ?? (mouseInside || pinned || forcedOpen || menuOpen) }

    /// Short delays: passing by does not open the widget, and slipping off the edge does not close it.
    private func followMouse() {
        pendingChange?.cancel()
        pendingChange = nil
        guard !dragging, shouldBeOpen != expanded else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.pendingChange = nil
            if !self.dragging { self.setExpanded(self.shouldBeOpen) }
        }
        pendingChange = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (expanded ? 0.35 : 0.1), execute: work)
    }

    func setExpanded(_ value: Bool) {
        guard value != expanded else { return }
        expanded = value
        layoutCard(animated: true)
        updateTrackingAreas()
        if value { onExpand?() } else if !mouseInside { cat.look(x: 0, y: 0) }
    }

    // MARK: Animation

    private func layoutCard(animated: Bool) {
        let size = expanded ? openSize : WidgetView.compact
        let move = animated && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        for item in [backdrop, card] { set(item, "bounds.size", NSValue(size: size), animated: move) }
        // On the compact card the scene moves along with the cat, so the same part stays behind its head.
        set(scene.layer, "position", NSValue(point: expanded ? .zero : CGPoint(x: -21, y: -14)), animated: move)
        let center = expanded ? CGPoint(x: Cat.size.width / 2, y: Cat.size.height / 2) : CGPoint(x: size.width / 2 - 1, y: 35)
        set(cat.root, "position", NSValue(point: center), animated: move)
        set(cat.root, "transform.scale", expanded ? 1 : 0.68, animated: move)
        // Each item leaves quickly and arrives late, so nothing overlaps while the card moves.
        let late = CAMediaTimingFunction(controlPoints: 0.8, 0, 1, 1)
        for item in [temps.layer, scene.scrim] {
            fade(item, to: expanded ? 0 : 1, duration: expanded ? 0.08 : 0.35, timing: late, animated: animated)
        }
        for item in [details.layer, causeStrip.layer, healthStrip.layer] {
            fade(item, to: expanded ? 1 : 0, duration: 0.2, timing: CAMediaTimingFunction(name: .easeOut), animated: animated)
        }

        if expanded { scene.setCompact(false) }
        let buttons = [pinButton, settingsButton]
        if expanded {
            for (index, button) in buttons.enumerated() {
                button.isHidden = false
                button.frame = NSRect(x: bounds.maxX - 32, y: cardRect.minY + 5 + CGFloat(index) * 28, width: 28, height: 28)
            }
        }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = animated ? (expanded ? 0.45 : 0.08) : 0
            context.timingFunction = late
            buttons.forEach { $0.animator().alphaValue = expanded ? 1 : 0 }
        }, completionHandler: { [weak self] in
            guard let self else { return }
            buttons.forEach { $0.isHidden = !self.expanded }
        })
        DispatchQueue.main.asyncAfter(deadline: .now() + (animated ? 0.7 : 0)) { [weak self] in
            guard let self, !self.expanded else { return }
            self.scene.setCompact(true)
        }
    }

    /// Starts from what is on screen now, so reversing halfway never jumps.
    private func set(_ target: CALayer, _ key: String, _ value: Any, animated: Bool) {
        let spring = CASpringAnimation(keyPath: key)
        spring.fromValue = target.presentation()?.value(forKeyPath: key) ?? target.value(forKeyPath: key)
        spring.toValue = value
        spring.stiffness = 210
        spring.damping = 28
        spring.duration = spring.settlingDuration
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        target.setValue(value, forKeyPath: key)
        CATransaction.commit()
        if animated { target.add(spring, forKey: key) } else { target.removeAnimation(forKey: key) }
    }

    private func fade(_ target: CALayer, to value: Float, duration: Double, timing: CAMediaTimingFunction, animated: Bool) {
        let animation = CABasicAnimation(keyPath: "opacity")
        animation.fromValue = target.presentation()?.opacity ?? target.opacity
        animation.toValue = value
        animation.duration = duration
        animation.timingFunction = timing
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        target.opacity = value
        CATransaction.commit()
        if animated { target.add(animation, forKey: "fade") }
    }

    // MARK: Dragging along the screen edge

    override func mouseDown(with event: NSEvent) {
        pressPoint = NSEvent.mouseLocation
        dragOffset = pressPoint.y - (window?.frame.midY ?? 0)
    }

    override func mouseDragged(with event: NSEvent) {
        let mouse = NSEvent.mouseLocation
        // A click with a slightly unsteady hand is still a click.
        guard dragging || hypot(mouse.x - pressPoint.x, mouse.y - pressPoint.y) > 3 else { return }
        dragging = true
        onDrag?(NSPoint(x: mouse.x, y: mouse.y - dragOffset))
    }

    override func mouseUp(with event: NSEvent) {
        guard dragging else { return click(at: convert(event.locationInWindow, from: nil)) }
        dragging = false
        onDragEnd?()
        followMouse()
    }

    // MARK: Clicking

    private func click(at point: NSPoint) {
        guard cardRect.contains(point) else { return }
        if let row = appRow(at: point), let app = causeStrip.apps?[row] {
            guard let menu = AppCloser.menu(for: app) else { return }
            menuOpen = true
            menu.popUp(positioning: nil, at: point, in: self)
            menuOpen = false
            setHover(nil)
            followMouse()
        } else if onHead(point) {
            cat.pet()
        }
    }

    private func onHead(_ point: NSPoint) -> Bool {
        cardRect.contains(point) && (!expanded || (point.x < cardRect.minX + Cat.size.width && point.y < cardRect.minY + Cat.size.height))
    }

    @objc private func petCat() { cat.pet() }

    // MARK: Watching the mouse

    /// Only while the mouse is over the card; leaving it turns the head back to the front.
    private func lookAtMouse() {
        let now = Date()
        guard now.timeIntervalSince(lastLook) > 0.05, mouseInside, let window, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        lastLook = now
        let center = CGPoint(x: cardRect.minX + (expanded ? 64 : 42), y: cardRect.minY + (expanded ? 54 : 38))
        let origin = window.convertPoint(toScreen: convert(center, to: nil)), mouse = NSEvent.mouseLocation
        let dx = mouse.x - origin.x, dy = origin.y - mouse.y
        // Full turn from 110 points away, a gentle one close by.
        let reach = max(hypot(dx, dy), 110)
        cat.look(x: dx / reach, y: dy / reach)
    }
}

extension WidgetView: NSMenuDelegate {
    /// Fills "Tutup app yang berat", the same choices as a click on a row.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        for app in causeStrip.apps ?? [] {
            guard let choices = AppCloser.menu(for: app), app.closable != nil else { continue }
            let item = NSMenuItem(title: app.text, action: nil, keyEquivalent: "")
            item.submenu = choices
            menu.addItem(item)
        }
        if menu.items.isEmpty {
            let item = NSMenuItem(title: tr("Tidak ada app yang perlu ditutup", "No app needs to be closed"), action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
        }
    }
}
