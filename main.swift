import AppKit
import IOKit
import IOKit.ps
import ServiceManagement
import os

// Private IOKit calls: macOS has no public API for chip temperature on Apple Silicon.
@_silgen_name("IOHIDEventSystemClientCreate")
func HIDClientCreate(_ allocator: CFAllocator?) -> Unmanaged<CFTypeRef>?
@_silgen_name("IOHIDEventSystemClientSetMatching")
func HIDClientSetMatching(_ client: CFTypeRef, _ matching: CFDictionary) -> Int32
@_silgen_name("IOHIDEventSystemClientCopyServices")
func HIDClientCopyServices(_ client: CFTypeRef) -> Unmanaged<CFArray>?
@_silgen_name("IOHIDServiceClientCopyProperty")
func HIDServiceCopyProperty(_ service: CFTypeRef, _ key: CFString) -> Unmanaged<CFTypeRef>?
@_silgen_name("IOHIDServiceClientCopyEvent")
func HIDServiceCopyEvent(_ service: CFTypeRef, _ type: Int64, _ options: Int32, _ timestamp: Int64) -> Unmanaged<CFTypeRef>?
@_silgen_name("IOHIDEventGetFloatValue")
func HIDEventGetFloat(_ event: CFTypeRef, _ field: Int32) -> Double

struct Fan {
    var rpm: Double
    var maximum: Double

    var atMaximum: Bool { rpm >= maximum * 0.97 }
    var text: String { rpm < 1 ? tr("Mati", "Off") : "\(Int(rpm.rounded()).formatted(.number.locale(Language.numbers))) rpm" }
}

struct Battery {
    var level: Int
    var charging: Bool
    /// Minutes until empty, or until full while charging. Nil while macOS is still working it out.
    var minutes: Int?
    var full = false
    /// Plugged in, but macOS is holding the charge where it is.
    var holding = false

    var symbol: String {
        charging ? "battery.100percent.bolt" : "battery.\(level >= 88 ? 100 : level >= 63 ? 75 : level >= 38 ? 50 : level >= 13 ? 25 : 0)percent"
    }

    var timeTitle: String { charging && !full && !holding ? tr("Penuh dalam", "Full in") : tr("Sisa baterai \(level)%", "Battery left \(level)%") }
    var timeText: String {
        if full { return tr("Penuh", "Full") }
        if holding { return tr("Tidak mengisi", "Not charging") }
        guard let minutes else { return tr("Menghitung…", "Calculating…") }
        return minutes < 60 ? tr("\(minutes) menit", "\(minutes) min") : tr("\(minutes / 60) jam \(minutes % 60) mnt", "\(minutes / 60) h \(minutes % 60) min")
    }

    var isLow: Bool { level <= 20 && !charging }
}

struct Sample {
    var cpu: Double?
    var gpu: Double?
    var cpuTemp: Double?
    var gpuTemp: Double?
    var ramUsed: Double?
    var fan: Fan?
    var battery: Battery?
    var network: NetworkSpeed?
    var accessories: [Accessory] = []
}

final class Sampler {
    private let host = mach_host_self()
    private var lastTicks: (busy: UInt64, total: UInt64)?
    private let smc = SMC()
    private let network = NetworkMeter()
    private let hidClient: CFTypeRef?
    private var cpuSensors: [CFTypeRef] = []
    private var gpuSensors: [CFTypeRef] = []

    init() {
        hidClient = HIDClientCreate(kCFAllocatorDefault)?.takeRetainedValue()
        guard let client = hidClient else { return }
        _ = HIDClientSetMatching(client, ["PrimaryUsagePage": 0xff00, "PrimaryUsage": 5] as CFDictionary)
        let services = (HIDClientCopyServices(client)?.takeRetainedValue() as? [AnyObject]) ?? []
        for service in services {
            let name = HIDServiceCopyProperty(service, "Product" as CFString)?.takeRetainedValue() as? String ?? ""
            if name.hasPrefix("pACC MTR") || name.hasPrefix("eACC MTR") { cpuSensors.append(service) }
            if name.hasPrefix("GPU MTR") { gpuSensors.append(service) }
        }
    }

    func read() -> Sample {
        Sample(cpu: cpuUsage(), gpu: gpuUsage(),
               cpuTemp: hottest(cpuSensors), gpuTemp: gpuTemperature(), ramUsed: ramUsed(),
               fan: fan(), battery: battery(), network: network.read(), accessories: Accessory.powerSources())
    }

    private func fan() -> Fan? {
        guard let rpm = smc?.float("F0Ac"), let maximum = smc?.float("F0Mx"), maximum > 0 else { return nil }
        return Fan(rpm: rpm, maximum: maximum)
    }

    private func battery() -> Battery? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in sources {
            guard let entry = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  entry[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let level = entry[kIOPSCurrentCapacityKey] as? Int else { continue }
            let plugged = entry[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue
            let filling = entry[kIOPSIsChargingKey] as? Bool == true
            // Reported as -1 for a few minutes after the charger goes in or out.
            let minutes = (entry[plugged ? kIOPSTimeToFullChargeKey : kIOPSTimeToEmptyKey] as? Int).flatMap { $0 > 0 ? $0 : nil }
            let full = plugged && (entry[kIOPSIsChargedKey] as? Bool == true || level >= 100)
            return Battery(level: level, charging: plugged, minutes: minutes, full: full, holding: plugged && !filling && !full)
        }
        return nil
    }

    /// The GPU's own sensors go blank now and then; the SMC keys (M1) keep reporting, so they come first.
    private func gpuTemperature() -> Double? {
        let values = ["Tg1b", "Tg4b"].compactMap { smc?.float($0) }.filter { $0 > 0 && $0 < 130 }
        return values.max() ?? hottest(gpuSensors)
    }

    private func hottest(_ sensors: [CFTypeRef]) -> Double? {
        let temperatureEvent: Int64 = 15
        return sensors.compactMap { sensor -> Double? in
            guard let event = HIDServiceCopyEvent(sensor, temperatureEvent, 0, 0)?.takeRetainedValue() else { return nil }
            let value = HIDEventGetFloat(event, Int32(temperatureEvent << 16))
            // Sensors on powered-down blocks report exactly 30.0 or a negative number.
            return value > 0 && value < 130 && value != 30.0 ? value : nil
        }.max()
    }

    private func cpuUsage() -> Double? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let (user, system, idle, nice) = info.cpu_ticks
        let busy = UInt64(user) + UInt64(system) + UInt64(nice)
        let total = busy + UInt64(idle)
        defer { lastTicks = (busy, total) }
        guard let last = lastTicks, total > last.total, busy >= last.busy else { return nil }
        return Double(busy - last.busy) / Double(total - last.total) * 100
    }

    private func gpuUsage() -> Double? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOAccelerator"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        let stats = IORegistryEntryCreateCFProperty(service, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? [String: Any]
        return (stats?["Device Utilization %"] as? NSNumber)?.doubleValue
    }

    // Same formula as "Memory Used" in Activity Monitor: app memory + wired + compressed.
    private func ramUsed() -> Double? {
        var info = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let pages = Double(info.internal_page_count) - Double(info.purgeable_count)
            + Double(info.wire_count) + Double(info.compressor_page_count)
        return pages * Double(vm_kernel_page_size)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private(set) var panel: NSPanel!
    private(set) var widget: WidgetView!
    private var timer: DispatchSourceTimer?
    private var healthTimer: DispatchSourceTimer?
    private var alarm = HeatAlarm()
    private var accessoriesRead = Date.distantPast
    private let settings = SettingsWindow()
    private let alertItem = NSMenuItem(title: tr("Notifikasi saat kepanasan", "Alert me when too hot"), action: #selector(toggleAlerts), keyEquivalent: "")
    private let loginItem = NSMenuItem(title: tr("Buka saat login", "Open at login"), action: #selector(toggleLogin), keyEquivalent: "")
    private let log = Logger(subsystem: "local.monitor-mac", category: "login")
    private let queue = DispatchQueue(label: "monitor.sampler", qos: .utility)
    private static let anchorKey = "dockAnchor"

    func applicationDidFinishLaunching(_ notification: Notification) {
        panel = NSPanel(contentRect: NSRect(origin: .zero, size: WidgetView.windowSize),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.title = "Cute Mac Monitoring"
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.allowsToolTipsWhenApplicationIsInactive = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false

        widget = WidgetView()
        widget.onDrag = { [weak self] in self?.dock(near: $0) }
        widget.onDragEnd = { [weak self] in self?.saveAnchor() }
        widget.onExpand = { [weak self] in self?.refreshApps(); self?.refreshAccessories() }
        widget.onSettings = { [weak self] in self?.showSettings() }
        settings.onClose = { [weak self] in self?.widget.preview(open: nil) }
        Appearance.shared.onChange = { [weak self] in self?.widget.apply($0) }
        panel.contentView = widget
        addMenuItems()
        restoreAnchor()
        panel.orderFrontRegardless()
        NotificationCenter.default.addObserver(self, selector: #selector(restoreAnchor),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)

        let sampler = Sampler()
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: 2, leeway: .milliseconds(200))
        timer.setEventHandler { [unowned self] in
            let sample = sampler.read()
            DispatchQueue.main.async {
                self.widget.update(sample)
                // Listing processes costs more than the sensors, so only do it while the list is visible.
                if self.widget.expanded { self.refreshApps(); self.refreshAccessories() }
                self.checkHeat(sample)
            }
        }
        timer.resume()
        self.timer = timer

        // Battery and SSD wear change over weeks; once an hour is plenty.
        let healthTimer = DispatchSource.makeTimerSource(queue: .global(qos: .utility))
        healthTimer.schedule(deadline: .now(), repeating: 3600, leeway: .seconds(60))
        healthTimer.setEventHandler { [unowned self] in
            let health = Health.read()
            DispatchQueue.main.async { self.widget.update(health) }
        }
        healthTimer.resume()
        self.healthTimer = healthTimer
    }

    private func showSettings() {
        settings.show()
        widget.preview(open: true)
    }

    private func refreshApps() {
        guard Appearance.shared.shows(.apps) else { return }
        queue.async { [weak self] in
            let apps = AppLoad.read()
            DispatchQueue.main.async { self?.widget.update(apps) }
        }
    }

    /// These levels change slowly and reading them starts a system tool, so at most twice a minute and only while visible.
    private func refreshAccessories() {
        guard Appearance.shared.shows(.accessories), Date().timeIntervalSince(accessoriesRead) > 30 else { return }
        accessoriesRead = Date()
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let accessories = Accessory.read()
            DispatchQueue.main.async { self?.widget.update(accessories) }
        }
    }

    // MARK: Heat alerts

    private var alertsOn: Bool { !UserDefaults.standard.bool(forKey: "alertsOff") }

    /// `open "Cute Mac Monitoring.app" --args --test-alert` sends one alert right away.
    private var testAlert = CommandLine.arguments.contains("--test-alert")

    private func checkHeat(_ sample: Sample) {
        guard alertsOn, let temperature = sample.cpuTemp else { return }
        guard testAlert || alarm.shouldAlert(temperature: temperature) else { return }
        testAlert = false
        queue.async { [weak self] in
            let apps = AppLoad.read()
            HeatNotifier.send(temperature: temperature, apps: apps) { self?.widget.showBriefly() }
        }
    }

    @objc private func toggleAlerts() {
        UserDefaults.standard.set(alertsOn, forKey: "alertsOff")
        if alertsOn { HeatNotifier.requestPermission() }
    }

    // MARK: Menu and opening at login

    private func addMenuItems() {
        guard let menu = widget.menu else { return }
        for (offset, item) in [alertItem, loginItem].enumerated() {
            item.target = self
            menu.insertItem(item, at: 2 + offset)
        }
        menu.delegate = self
        if alertsOn { HeatNotifier.requestPermission() }
        // Turned on once, on the first run; after that the menu decides.
        if !UserDefaults.standard.bool(forKey: "loginItemSet") {
            UserDefaults.standard.set(true, forKey: "loginItemSet")
            setLogin(true)
        }
        log.notice("open at login status: \(SMAppService.mainApp.status.rawValue)")
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        alertItem.state = alertsOn ? .on : .off
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    @objc private func toggleLogin() { setLogin(SMAppService.mainApp.status != .enabled) }

    private func setLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            log.error("open at login failed: \(error.localizedDescription, privacy: .public)")
        }
        if on, SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }

    /// Puts the widget on the right edge of the screen that holds `point`, at the height of `point`.
    private func dock(near point: NSPoint) {
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(point, $0.frame, false) }) ?? NSScreen.main else { return }
        let area = screen.visibleFrame, half = WidgetView.windowSize.height / 2
        let centerY = max(area.minY + half, min(point.y, area.maxY - half))
        panel.setFrameOrigin(NSPoint(x: area.maxX - WidgetView.windowSize.width, y: centerY - half))
    }

    private func saveAnchor() {
        UserDefaults.standard.set(NSStringFromPoint(NSPoint(x: panel.frame.maxX - 1, y: panel.frame.midY)), forKey: AppDelegate.anchorKey)
    }

    @objc private func restoreAnchor() {
        if let saved = UserDefaults.standard.string(forKey: AppDelegate.anchorKey) {
            dock(near: NSPointFromString(saved))
        } else if let area = NSScreen.main?.visibleFrame {
            dock(near: NSPoint(x: area.maxX - 1, y: area.midY))
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
