import AppKit

/// Colors for dark and light. Each one keeps at least 4.5:1 against every theme of its mode.
enum Palette {
    /// Set by `Appearance`, from the user's choice or from the system.
    fileprivate(set) static var light = false
    static var mode: String { light ? "light" : "dark" }
    static var plainGround: NSColor { light ? NSColor(srgbRed: 0.95, green: 0.95, blue: 0.96, alpha: 1) : NSColor(srgbRed: 0.13, green: 0.13, blue: 0.14, alpha: 1) }
}

extension NSColor {
    private static func pick(_ dark: Int, _ light: Int) -> NSColor {
        let v = Palette.light ? light : dark
        return NSColor(srgbRed: CGFloat(v >> 16) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
    }
    /// Values.
    static var ink: NSColor { pick(0xFFFFFF, 0x10151C) }
    /// Labels next to the values.
    static var dimLabel: NSColor { ink.withAlphaComponent(Palette.light ? 0.86 : 0.8) }
    static var hairline: NSColor { ink.withAlphaComponent(0.14) }
    static var alertRed: NSColor { pick(0xFF786B, 0x8A0C04) }
    static var alertOrange: NSColor { pick(0xFF9F0A, 0x6E3300) }
    static var cpuGraph: NSColor { pick(0x40C8E0, 0x00677D) }
    static var gpuGraph: NSColor { pick(0xC98CFF, 0x7426C9) }
}

struct Theme: Identifiable {
    let id: String
    let name: String

    static let plain = Theme(id: "polos", name: tr("Polos", "Plain"))
    static let all = [
        Theme(id: "taman", name: tr("Taman bunga", "Flower garden")), Theme(id: "kota", name: tr("Kota malam", "City night")),
        Theme(id: "laut", name: tr("Bawah laut", "Under the sea")), Theme(id: "gunung", name: tr("Gunung senja", "Volcano at dusk")),
        Theme(id: "benang", name: tr("Planet benang", "Yarn planet")), Theme(id: "meja", name: tr("Meja kerja hujan", "Rainy desk")),
        Theme(id: "bakso", name: tr("Gerobak bakso", "Meatball cart")), Theme(id: "mendung", name: tr("Mega mendung", "Batik clouds")),
        Theme(id: "balon", name: tr("Balon udara", "Hot-air balloon")), Theme(id: "piksel", name: tr("Gim piksel", "Pixel game")),
        Theme(id: "kapur", name: tr("Coretan kapur", "Chalk doodles")), Theme(id: "cat-air", name: tr("Cat air", "Watercolor")),
        Theme(id: "kertas", name: tr("Potongan kertas", "Paper cutout")), Theme(id: "komik", name: tr("Komik pop-art", "Pop-art comic")),
        Theme(id: "clay", name: tr("3D tanah liat", "3D clay")), Theme(id: "anime", name: tr("Anime senja", "Anime sunset")),
        Theme(id: "voksel", name: tr("3D voksel", "3D voxels")), Theme(id: "desa", name: tr("Diorama clay", "Clay village")),
        Theme(id: "balon-3d", name: tr("3D balon mengilap", "Shiny 3D balloons")), Theme(id: "neon", name: tr("Neon 3D", "3D neon")),
        plain,
    ]

    var folder: URL { Bundle.main.resourceURL!.appendingPathComponent("themes/\(id)") }
    /// Small still picture for the settings. Nil for the plain theme.
    func thumbnail(light: Bool) -> NSImage? {
        NSImage(contentsOf: folder.appendingPathComponent((light ? "light" : "dark") + "-thumb.png"))
    }
}

/// Everything the opened card can show.
enum Metric: String, CaseIterable, Identifiable {
    case cpu, gpu, ram, apps, battery, ssd, fan, batteryTime, network, accessories

    /// Shown in the strip at the bottom of the card, in this order.
    static let strip: [Metric] = [.batteryTime, .ssd, .battery, .fan, .network, .accessories]
    /// Off until the user turns them on.
    static let hiddenAtFirst: Set<Metric> = [.network]
    var id: String { rawValue }

    var name: String {
        switch self {
        case .cpu: return tr("CPU: grafik, pemakaian, suhu", "CPU: graph, usage, temperature")
        case .gpu: return tr("GPU: grafik, pemakaian, suhu", "GPU: graph, usage, temperature")
        case .ram: return tr("RAM terpakai", "RAM in use")
        case .apps: return tr("App yang paling membebani CPU", "Apps using the most CPU")
        case .battery: return tr("Kesehatan baterai", "Battery health")
        case .ssd: return tr("Kesehatan SSD", "SSD health")
        case .fan: return tr("Kipas", "Fan")
        case .batteryTime: return tr("Sisa waktu baterai", "Battery time left")
        case .network: return tr("Kecepatan internet", "Internet speed")
        case .accessories: return tr("Baterai headset, mouse, keyboard", "Headset, mouse, keyboard battery")
        }
    }
}

/// What each of the two places under the cat can show on the compact card.
enum CompactItem: String, CaseIterable, Identifiable {
    case cpuTemp, gpuTemp, cpuUse, gpuUse, ram, battery, none
    var id: String { rawValue }

    var name: String {
        switch self {
        case .cpuTemp: return tr("Suhu CPU", "CPU temperature")
        case .gpuTemp: return tr("Suhu GPU", "GPU temperature")
        case .cpuUse: return tr("Pemakaian CPU", "CPU usage")
        case .gpuUse: return tr("Pemakaian GPU", "GPU usage")
        case .ram: return tr("RAM terpakai", "RAM in use")
        case .battery: return tr("Isi baterai", "Battery level")
        case .none: return tr("Kosong", "Nothing")
        }
    }
}

enum LightMode: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }

    var name: String {
        switch self {
        case .system: return tr("Ikut sistem", "Match system")
        case .light: return tr("Terang", "Light")
        case .dark: return tr("Gelap", "Dark")
        }
    }
}

/// The user's choices. Saved right away and announced through `onChange`.
final class Appearance: ObservableObject {
    enum Change { case theme, metrics, compact, character }
    static let shared = Appearance()
    var onChange: ((Change) -> Void)?
    private let store = UserDefaults.standard

    @Published var characterID: String { didSet { store.set(characterID, forKey: "character"); onChange?(.character) } }
    @Published var themeID: String { didSet { store.set(themeID, forKey: "theme"); onChange?(.theme) } }
    @Published var lightMode: LightMode { didSet { store.set(lightMode.rawValue, forKey: "lightMode"); resolveMode() } }
    /// Whether light colors are in use now.
    @Published private(set) var light = false
    private var systemMode: NSKeyValueObservation?
    @Published private(set) var hidden: Set<Metric> {
        didSet { store.set(hidden.map(\.rawValue).sorted(), forKey: "hiddenMetrics"); onChange?(.metrics) }
    }
    @Published var left: CompactItem { didSet { store.set(left.rawValue, forKey: "compactLeft"); onChange?(.compact) } }
    @Published var right: CompactItem { didSet { store.set(right.rawValue, forKey: "compactRight"); onChange?(.compact) } }

    private init() {
        let animal = store.string(forKey: "character") ?? ""
        characterID = Character.all.contains { $0.id == animal } ? animal : Character.matchOn.id
        let saved = store.string(forKey: "theme") ?? ""
        themeID = Theme.all.contains { $0.id == saved } ? saved : Theme.all[0].id
        hidden = store.stringArray(forKey: "hiddenMetrics").map { Set($0.compactMap(Metric.init)) } ?? Metric.hiddenAtFirst
        left = CompactItem(rawValue: store.string(forKey: "compactLeft") ?? "") ?? .cpuTemp
        right = CompactItem(rawValue: store.string(forKey: "compactRight") ?? "") ?? .gpuTemp
        lightMode = LightMode(rawValue: store.string(forKey: "lightMode") ?? "") ?? .system
        resolveMode()
        systemMode = NSApplication.shared.observe(\.effectiveAppearance) { [weak self] _, _ in
            DispatchQueue.main.async { self?.resolveMode() }
        }
    }

    private func resolveMode() {
        let system = NSApplication.shared.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .aqua
        let new = lightMode == .system ? system : lightMode == .light
        guard new != light else { return }
        light = new
        Palette.light = new
        onChange?(.theme)
    }

    var character: Character { Character.all.first { $0.id == characterID } ?? .matchOn }
    var theme: Theme { Theme.all.first { $0.id == themeID } ?? Theme.all[0] }
    func shows(_ metric: Metric) -> Bool { !hidden.contains(metric) }
    func set(_ metric: Metric, shown: Bool) {
        if shown { hidden.remove(metric) } else { hidden.insert(metric) }
    }
}
