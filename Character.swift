import AppKit
import simd

/// Text in the Mac's language: Indonesian, or English for every other language.
enum Language {
    static let indonesian = Locale.preferredLanguages.first.map { $0.hasPrefix("id") || $0.hasPrefix("in-") } ?? false
    static let numbers = Locale(identifier: indonesian ? "id_ID" : "en_US")
}

func tr(_ indonesian: String, _ english: String) -> String { Language.indonesian ? indonesian : english }

/// An animal the user can choose. `theme-src/karakter.py` makes its model.
struct Character: Identifiable, Equatable {
    let id: String, name: String
    /// What it "says" when it is petted a lot.
    let sound: String

    static let matchOn = Character(id: "match-on", name: tr("Kucing MATCH ON", "MATCH ON cat"), sound: "prrr")
    static let all = [
        matchOn,
        Character(id: "kucing-putih", name: tr("Kucing putih", "White cat"), sound: "prrr"),
        Character(id: "shiba", name: "Shiba", sound: tr("guk!", "woof!")),
        Character(id: "pudel", name: tr("Pudel", "Poodle"), sound: tr("guk!", "woof!")),
        Character(id: "panda", name: "Panda", sound: "hmmm"),
        Character(id: "rubah", name: tr("Rubah", "Fox"), sound: "yip!"),
    ]

    private var folder: URL { Bundle.main.resourceURL!.appendingPathComponent("karakter/\(id)") }
    var isMatchOn: Bool { self == .matchOn }
    var picture: URL { isMatchOn ? Bundle.main.resourceURL!.appendingPathComponent("head.png") : folder.appendingPathComponent("head.png") }
    var hotPicture: URL? { isMatchOn ? Bundle.main.resourceURL!.appendingPathComponent("head-hot.png") : nil }

    /// The model, and where the drawn parts of the face lie on it.
    var model: (url: URL, look: Look)? {
        let own = Bundle.main.resourceURL!.appendingPathComponent("head3d.bin")
        if isMatchOn, FileManager.default.fileExists(atPath: own.path) { return (own, .detailed) }
        return look.map { (folder.appendingPathComponent("model.bin"), $0) }
    }

    var look: Look? { (try? Data(contentsOf: folder.appendingPathComponent("info.json"))).flatMap { try? JSONDecoder().decode(Look.self, from: $0) } }

    struct Look: Decodable {
        /// For each part three points of the model: the middle, one to the right, one below.
        let planes: [String: [SIMD3<Float>]]
        /// How much lower the mouth is than the MATCH ON cat's.
        let mouth: CGFloat
        /// Gray of the lines on the fur: dark, or light on a panda's eye patches.
        let ink: CGFloat
        /// Points to move the head down, for tall ears.
        var lower: CGFloat = 0
        let fur: [CGFloat]?, furHot: [CGFloat]?

        /// `head3d.bin`, a finer model of the MATCH ON cat. It is optional.
        static let detailed = Look(planes: [
            "leftEye": [[-0.3311, -0.5792, -0.2377], [-0.2369, -0.6037, -0.2408], [-0.3296, -0.5937, -0.3329]],
            "rightEye": [[0.2936, -0.5775, -0.2375], [0.389, -0.5522, -0.2342], [0.2923, -0.592, -0.3327]],
            "mouth": [[-0.0184, -0.6396, -0.6445], [0.0723, -0.6385, -0.6445], [-0.0191, -0.5312, -0.7394]],
            "leftCheek": [[-0.4552, -0.5631, -0.4975], [-0.3576, -0.6066, -0.4996], [-0.4615, -0.5179, -0.5906]],
            "rightCheek": [[0.4182, -0.5571, -0.4972], [0.518, -0.5135, -0.4949], [0.4246, -0.507, -0.5903]],
        ], mouth: 0, ink: 0.1, fur: nil, furHot: nil)
    }
}
