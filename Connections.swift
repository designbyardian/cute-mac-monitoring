import Foundation
import IOKit
import IOKit.ps

// Private IOKit call behind macOS's own battery widget: the public one leaves accessories out.
@_silgen_name("IOPSCopyPowerSourcesByType")
private func PowerSourcesByType(_ type: Int32) -> Unmanaged<CFTypeRef>?

/// Bytes per second over Wi-Fi and Ethernet, everything on this Mac together.
struct NetworkSpeed {
    var down: Double
    var up: Double

    var text: String { "↓ \(NetworkSpeed.short(down))  ↑ \(NetworkSpeed.short(up))" }

    /// 1,2 MB, 85 KB, 0 KB.
    private static func short(_ bytes: Double) -> String {
        if bytes < 999_500 { return "\(Int((bytes / 1000).rounded())) KB" }
        let mega = bytes / 1_000_000
        return mega < 9.95 ? String(format: "%.1f MB", locale: Language.numbers, mega) : "\(Int(mega.rounded())) MB"
    }
}

/// Turns the system's running byte totals into a speed.
final class NetworkMeter {
    private var last: (counts: [UInt16: (down: UInt64, up: UInt64)], time: UInt64)?

    /// Nil on the first call, because a speed needs two readings.
    func read() -> NetworkSpeed? {
        guard let counts = NetworkMeter.totals() else { return nil }
        // Keeps counting during sleep, so waking up does not show a false peak.
        let now = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)
        defer { last = (counts, now) }
        guard let last, now > last.time else { return nil }
        var down: UInt64 = 0, up: UInt64 = 0
        for (index, new) in counts {
            // An interface that just appeared or was reset has no earlier reading to compare with.
            guard let old = last.counts[index], new.down >= old.down, new.up >= old.up else { continue }
            down += new.down - old.down
            up += new.up - old.up
        }
        let seconds = Double(now - last.time) / 1e9
        return NetworkSpeed(down: Double(down) / seconds, up: Double(up) / seconds)
    }

    /// Per interface, from the 64-bit counters; the older 32-bit ones restart every 4 GB.
    private static func totals() -> [UInt16: (down: UInt64, up: UInt64)]? {
        var query = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0], length = 0
        guard sysctl(&query, 6, nil, &length, nil, 0) == 0, length > 0 else { return nil }
        // Room for an interface that appears between the two calls.
        length += 4096
        var buffer = [UInt8](repeating: 0, count: length)
        guard sysctl(&query, 6, &buffer, &length, nil, 0) == 0 else { return nil }
        var result: [UInt16: (down: UInt64, up: UInt64)] = [:]
        buffer.withUnsafeBytes { raw in
            var offset = 0
            while offset + MemoryLayout<if_msghdr>.size <= length {
                let header = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr.self)
                guard header.ifm_msglen > 0 else { break }
                if Int32(header.ifm_type) == RTM_IFINFO2, offset + MemoryLayout<if_msghdr2>.size <= length {
                    let info = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
                    var name = [CChar](repeating: 0, count: Int(IF_NAMESIZE))
                    // Only "en": a VPN's traffic also passes through Wi-Fi and would count twice.
                    if if_indextoname(UInt32(info.ifm_index), &name) != nil, String(cString: name).hasPrefix("en") {
                        result[info.ifm_index] = (info.ifm_data.ifi_ibytes, info.ifm_data.ifi_obytes)
                    }
                }
                offset += Int(header.ifm_msglen)
            }
        }
        return result
    }
}

/// The battery of a connected mouse, keyboard or pair of headphones.
struct Accessory: Equatable {
    var kind: String
    var level: Int

    /// Quick: what macOS lists as accessory power sources. Covers most headsets, also from other brands.
    static func powerSources() -> [Accessory] {
        let accessoryType: Int32 = 4
        guard let info = PowerSourcesByType(accessoryType)?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return [] }
        return parse(sources.compactMap { IOPSGetPowerSourceDescription(info, $0)?.takeUnretainedValue() as? [String: Any] })
    }

    static func parse(_ entries: [[String: Any]]) -> [Accessory] {
        // AirPods come as separate parts of one group.
        var groups: [String: Accessory] = [:]
        for entry in entries {
            guard let level = entry[kIOPSCurrentCapacityKey] as? Int, entry[kIOPSTypeKey] as? String == "Accessory Source" else { continue }
            let name = entry[kIOPSNameKey] as? String ?? "", part = entry["Part Identifier"] as? String ?? ""
            guard part != "Case" else { continue }
            let item = Accessory(kind: kind(name: name, type: entry["Accessory Category"] as? String ?? ""), level: level)
            let group = entry["Group Identifier"] as? String ?? entry["Accessory Identifier"] as? String ?? name
            if groups[group].map({ level < $0.level }) ?? true { groups[group] = item }
        }
        return groups.values.sorted { $0.level < $1.level }
    }

    /// The slower sources. Runs a system tool, so call it off the main thread.
    static func read() -> [Accessory] {
        let bluetooth = runTool("/usr/sbin/system_profiler", ["SPBluetoothDataType", "-json"]).map(parse) ?? []
        // Apple's own mice and keyboards also report here, sometimes only here.
        return merge(bluetooth, appleInputDevices())
    }

    static func merge(_ first: [Accessory], _ second: [Accessory]) -> [Accessory] {
        let extra = second.filter { item in !first.contains { $0.kind == item.kind } }
        return (first + extra).sorted { $0.level < $1.level }
    }

    static func parse(_ data: Data) -> [Accessory] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let sections = root["SPBluetoothDataType"] as? [[String: Any]] else { return [] }
        let connected = sections.flatMap { $0["device_connected"] as? [[String: Any]] ?? [] }
        return connected.flatMap { $0 }.compactMap { name, value in
            guard let info = value as? [String: Any] else { return nil }
            func level(_ key: String) -> Int? { (info["device_batteryLevel" + key] as? String).flatMap { Int($0.filter(\.isNumber)) } }
            // The emptiest side decides how long both ears can go on. The case only counts when it is all there is.
            guard let level = [level("Main"), level("Left"), level("Right")].compactMap({ $0 }).min() ?? level("Case") else { return nil }
            return Accessory(kind: kind(name: name, type: info["device_minorType"] as? String ?? ""), level: level)
        }
    }

    private static func appleInputDevices() -> [Accessory] {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("AppleDeviceManagementHIDEventService"), &iterator) == KERN_SUCCESS else { return [] }
        defer { IOObjectRelease(iterator) }
        var result: [Accessory] = []
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            func property(_ key: String) -> Any? { IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() }
            guard let level = property("BatteryPercent") as? Int else { continue }
            result.append(Accessory(kind: kind(name: property("Product") as? String ?? "", type: ""), level: level))
        }
        return result
    }

    /// The kind in the user's language.
    var title: String { kind == "Stik gim" ? tr(kind, "Game controller") : kind == "Perangkat" ? tr(kind, "Device") : kind }

    var symbol: String {
        switch kind {
        case "AirPods": return "airpodspro"
        case "Mouse": return "computermouse"
        case "Keyboard": return "keyboard"
        case "Trackpad": return "rectangle.and.hand.point.up.left"
        case "Speaker": return "hifispeaker"
        case "Stik gim": return "gamecontroller"
        case "Headset": return "headphones"
        default: return "dot.radiowaves.left.and.right"
        }
    }

    private static func kind(name: String, type: String) -> String {
        let text = (name + " " + type).lowercased()
        for (word, kind) in [("airpods", "AirPods"), ("trackpad", "Trackpad"), ("mouse", "Mouse"), ("keyboard", "Keyboard"),
                             ("headphone", "Headset"), ("headset", "Headset"), ("speaker", "Speaker"), ("game", "Stik gim")] where text.contains(word) {
            return kind
        }
        return "Perangkat"
    }
}
