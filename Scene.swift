import AppKit

/// The living illustration behind the readout: still pictures and moving parts, stacked in order.
/// The parts and their moves come from `themes/<id>/<dark|light>.json`, made by `theme-src/build.py`.
final class Scene {
    static let size = CGSize(width: 382, height: 226)
    let layer = CALayer()
    /// Covers the lower edge of the compact card, where its two values stand.
    let scrim = CAGradientLayer()
    private(set) var ground = NSColor.black

    private var parts: [Part] = []
    private var compact = false
    private var hot = false
    private var pace: Float = 1

    private struct Spec: Decodable {
        let file: String
        let frame: [CGFloat]
        var anims: [String]?
        var pivot: [CGFloat]?
        var hot: [CGFloat]?
        var clip: [[CGFloat]]?
    }

    /// `holder` carries the state (too hot), `picture` carries the endless moves.
    private struct Part {
        let holder: CALayer
        let picture: CALayer
        let spec: Spec
    }

    init() {
        layer.bounds = CGRect(origin: .zero, size: Scene.size)
        layer.anchorPoint = .zero
        scrim.anchorPoint = .zero
        scrim.locations = [0, 0.42, 1]
        load(Appearance.shared.theme, animated: false)
    }

    func load(_ theme: Theme, animated: Bool) {
        let folder = theme.folder, mode = Palette.mode
        let specs = (try? Data(contentsOf: folder.appendingPathComponent(mode + ".json")))
            .flatMap { try? JSONDecoder().decode([Spec].self, from: $0) } ?? []
        if animated, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            let fade = CATransition()
            fade.duration = 0.25
            layer.add(fade, forKey: "theme")
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.sublayers?.forEach { $0.removeFromSuperlayer() }
        parts = specs.map { build($0, folder) }
        addFoot()
        let still = theme.thumbnail(light: Palette.light)?.cgImage(forProposedRect: nil, context: nil, hints: nil)
        ground = still.flatMap(Scene.lowerEdgeColor) ?? Palette.plainGround
        layer.backgroundColor = ground.cgColor
        scrim.colors = [0, 0.94, 0.94].map { ground.withAlphaComponent($0).cgColor }
        hideLowerParts()
        applyHeat()
        CATransaction.commit()
        startMoving()
    }

    private func build(_ spec: Spec, _ folder: URL) -> Part {
        let frame = CGRect(x: spec.frame[0], y: spec.frame[1], width: spec.frame[2], height: spec.frame[3])
        let pivot = spec.pivot.map { CGPoint(x: $0[0], y: $0[1]) } ?? CGPoint(x: frame.midX, y: frame.midY)
        let picture = CALayer(), holder = CALayer()
        picture.contents = NSImage(contentsOf: folder.appendingPathComponent(spec.file))?.cgImage(forProposedRect: nil, context: nil, hints: nil)
        for item in [picture, holder] {
            item.bounds = CGRect(origin: .zero, size: frame.size)
            item.anchorPoint = CGPoint(x: (pivot.x - frame.minX) / frame.width, y: (pivot.y - frame.minY) / frame.height)
        }
        holder.position = pivot
        picture.position = CGPoint(x: pivot.x - frame.minX, y: pivot.y - frame.minY)
        holder.addSublayer(picture)
        if let clip = spec.clip {
            let window = CALayer(), mask = CAShapeLayer(), path = CGMutablePath()
            window.frame = CGRect(origin: .zero, size: Scene.size)
            path.addLines(between: clip.map { CGPoint(x: $0[0], y: $0[1]) })
            mask.path = path
            window.mask = mask
            window.addSublayer(holder)
            layer.addSublayer(window)
        } else {
            layer.addSublayer(holder)
        }
        return Part(holder: holder, picture: picture, spec: spec)
    }

    /// Continues the picture below its lower edge, for the second row of the bottom strip.
    /// A mirror image, so colors and grain meet without a seam.
    private func addFoot() {
        let height = HealthStrip.rowHeight
        for part in parts where part.spec.anims == nil && part.spec.frame[2] >= Scene.size.width && part.spec.frame[1] + part.spec.frame[3] >= Scene.size.height {
            let foot = CALayer(), share = height / part.spec.frame[3]
            foot.contents = part.picture.contents
            foot.contentsRect = CGRect(x: 0, y: 1 - share, width: 1, height: share)
            foot.frame = CGRect(x: 0, y: Scene.size.height, width: Scene.size.width, height: height)
            foot.transform = CATransform3DMakeScale(1, -1, 1)
            layer.addSublayer(foot)
        }
    }

    // MARK: State

    /// Parts below the compact card would move unseen, so they leave until the card opens again.
    func setCompact(_ value: Bool) {
        compact = value
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        hideLowerParts()
        CATransaction.commit()
    }

    private func hideLowerParts() {
        for part in parts where part.spec.anims != nil { part.holder.isHidden = compact && part.spec.frame[1] > 102 }
    }

    /// Follows the cat's mood: everything hurries when the Mac is too hot and slows down while it sleeps.
    func react(to pose: Pose) {
        let isHot = pose == .hot || pose == .angry
        let newPace: Float = isHot ? 2 : pose == .asleep ? 0.5 : 1
        if newPace != pace {
            pace = newPace
            // Keeps every part where it is; only the speed changes.
            let now = CACurrentMediaTime(), local = layer.convertTime(now, from: nil)
            layer.speed = newPace
            layer.timeOffset = local
            layer.beginTime = now
        }
        guard isHot != hot else { return }
        hot = isHot
        CATransaction.begin()
        CATransaction.setAnimationDuration(1.5)
        applyHeat()
        CATransaction.commit()
    }

    private func applyHeat() {
        for part in parts {
            guard let change = part.spec.hot else { continue }
            let turn = CATransform3DMakeRotation(change[0] * .pi / 180, 0, 0, 1)
            part.holder.transform = hot ? CATransform3DConcat(turn, CATransform3DMakeTranslation(change[1], change[2], 0)) : CATransform3DIdentity
            part.holder.opacity = hot ? Float(change[3]) : 1
        }
    }

    // MARK: Motion

    private func startMoving() {
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        for part in parts { for text in part.spec.anims ?? [] { move(part.picture, text) } }
    }

    /// The words are listed in `theme-src/scenes.py`.
    private func move(_ target: CALayer, _ text: String) {
        let halves = text.split(separator: "@"), words = halves[0].split(separator: " ")
        let n = words.dropFirst().compactMap { Double($0) }, delay = halves.count > 1 ? Double(halves[1]) ?? 0 : 0
        func add(_ key: String, _ values: [Double], _ duration: Double, at times: [Double]? = nil, smooth: Bool = true, steps: Bool = false) {
            let animation = CAKeyframeAnimation(keyPath: key)
            animation.values = values
            animation.keyTimes = times.map { $0.map { NSNumber(value: $0) } }
            animation.duration = duration
            animation.repeatCount = .infinity
            animation.timeOffset = delay
            animation.isRemovedOnCompletion = false
            if steps { animation.calculationMode = .discrete } else if smooth {
                animation.timingFunctions = Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: values.count - 1)
            }
            // The widget reports load, so it must not add much of its own.
            animation.preferredFrameRateRange = CAFrameRateRange(minimum: 10, maximum: 24, preferred: 20)
            target.add(animation, forKey: String(words[0]) + key)
        }
        let turn = "transform.rotation.z", x = "transform.translation.x", y = "transform.translation.y"
        switch words[0] {
        case "sway": add(turn, [-n[0], n[0], -n[0]].map { $0 * .pi / 180 }, n[1])
        case "spin": add(turn, [0, 2 * .pi], n[0], smooth: false)
        case "bob": add(x, [0, n[0], 0], n[2]); add(y, [0, n[1], 0], n[2])
        case "beat": add("transform.scale", [1, n[0], 1], n[1])
        case "flap": add("transform.scale.x", [1, n[0], 1], n[1])
        case "blink": add("opacity", [1, n[0], 1], n[1])
        case "flicker": add("opacity", [1, 1, 0.25, 1, 0.45, 1, 1], n[0], at: [0, 0.86, 0.88, 0.9, 0.93, 0.95, 1], smooth: false)
        case "hop": add(x, [0, n[0]], n[2], at: [0, 0.5, 1], steps: true); add(y, [0, n[1]], n[2], at: [0, 0.5, 1], steps: true)
        case "rise":
            add(x, [0, n[0]], n[2], smooth: false); add(y, [0, n[1]], n[2], smooth: false)
            add("opacity", [0, 1, 1, 0], n[2], at: [0, 0.2, 0.65, 1], smooth: false)
        case "drift":
            add(x, [-n[0] / 2, n[0] / 2], n[1], smooth: false)
            add("opacity", [0, 1, 1, 0], n[1], at: [0, 0.15, 0.85, 1], smooth: false)
        case "path":
            let points = stride(from: 1, to: n.count - 1, by: 2).map { (n[$0], n[$0 + 1]) } + [(n[1], n[2])]
            add(x, points.map(\.0), n[0]); add(y, points.map(\.1), n[0])
        default: assertionFailure("unknown move \(text)")
        }
    }

    /// Average color of the strip at the bottom, where the scene is plain in every theme.
    private static func lowerEdgeColor(_ image: CGImage) -> NSColor? {
        guard let strip = image.cropping(to: CGRect(x: 0, y: image.height * 9 / 10, width: image.width, height: image.height / 10)) else { return nil }
        var pixel = [UInt8](repeating: 0, count: 4)
        guard let context = CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.interpolationQuality = .medium
        context.draw(strip, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        let c = pixel.map { CGFloat($0) / 255 }
        return NSColor(srgbRed: c[0], green: c[1], blue: c[2], alpha: 1)
    }
}
