import AppKit

enum Mood: Int {
    case calm, warm, hot, angry

    // Dropping to a calmer mood needs 2 extra degrees, so the face does not flicker at a limit.
    static func next(from current: Mood, temperature t: Double) -> Mood {
        let limits: [Double] = [65, 80, 95]
        let up = Mood(rawValue: limits.filter { t >= $0 }.count)!
        let down = Mood(rawValue: limits.filter { t >= $0 - 2 }.count)!
        return up.rawValue > current.rawValue ? up : down.rawValue < current.rawValue ? down : current
    }
}

/// What the cat shows. Heat wins over a low battery, and a low battery wins over sleep.
enum Pose {
    case calm, warm, hot, angry, weak, asleep

    init(mood: Mood, batteryLow: Bool, idle: Bool) {
        switch mood {
        case .angry: self = .angry
        case .hot: self = .hot
        case .warm: self = batteryLow ? .weak : .warm
        case .calm: self = batteryLow ? .weak : idle ? .asleep : .calm
        }
    }

    var label: String {
        switch self {
        case .calm: return tr("santai", "relaxed")
        case .warm: return tr("mulai gerah", "getting warm")
        case .hot: return tr("kepanasan", "too hot")
        case .angry: return tr("emosi", "furious")
        case .weak: return tr("lemas, baterai hampir habis", "weak, battery almost empty")
        case .asleep: return tr("tidur", "asleep")
        }
    }
}

/// A short reaction that covers the current pose.
enum Act { case petted, refusing, yawning }

final class Cat {
    static let size = NSSize(width: 124, height: 102)
    private static let headWidth: CGFloat = 104
    // Drawing coordinates are pixels of the original 1600 px artwork; the head was cropped at (285, 195).
    private static let crop = CGRect(x: 285, y: 195, width: 1030, height: 845)
    private let k = Cat.headWidth / Cat.crop.width

    private var mood = Mood.calm
    private(set) var pose = Pose.calm
    private var batteryLow = false
    private var quietSince: Date?
    private var smoothed: Double?
    private var blinkTimer: Timer?
    private var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    let root = CALayer()
    /// Turns the head toward the mouse. The head itself keeps its own small movements.
    private let neck = CALayer()
    private let head = CALayer()
    private let hotFace = CALayer()
    /// Nil without a usable GPU; the head is then a flat picture.
    private var model: Head3D?
    /// Parts of the face that follow the model.
    private var planes: [Head3D.Part: CALayer] = [:]
    private var lids: [CALayer] = []
    private var eyes: [CALayer] = []
    private var sockets: [CALayer] = []
    private var shutLines: [CAShapeLayer] = []
    private var hearts: [CAShapeLayer] = []
    private var heartEyes: [CALayer] = []
    private var blush: [CALayer] = []
    private let purr = CATextLayer()
    /// Points of stroking so far. More of it brings a stronger reaction; it wears off after a pause.
    private var affection: CGFloat = 0
    private var lastStroke: (point: CGPoint, direction: CGVector, time: Date)?
    /// 1 content, 2 purring, 3 in love.
    private(set) var delight = 0
    private(set) var act: Act?
    private var actEnd: DispatchWorkItem?
    private var nextYawn = Date.distantPast
    private var closedEyes: [CALayer] = []
    private var closedLids: [CAShapeLayer] = []
    private var brows: [CALayer] = []
    private let pantingMouth = CALayer()
    private let gritMouth = CALayer()
    private var drops: [CAShapeLayer] = []
    private var puffs: [CALayer] = []
    private var snores: [CATextLayer] = []
    private let batteryBadge = CALayer()

    private var character: Character
    private var look: Character.Look?
    private var heat = 60.0

    init(_ character: Character) {
        self.character = character
        root.bounds = CGRect(origin: .zero, size: Cat.size)
        buildSteam()
        neck.frame = root.bounds
        neck.addSublayer(head)
        root.addSublayer(neck)
        buildHead()
        buildSnores()
        buildHearts()
        buildBatteryBadge()
        apply(animated: false)
        blinkTimer = Timer.scheduledTimer(withTimeInterval: 4.5, repeats: true) { [weak self] _ in self?.blink(); self?.yawnIfLate() }
        blinkTimer?.tolerance = 1.5
    }

    func update(_ sample: Sample, now: Date = Date()) {
        if let temperature = sample.cpuTemp {
            smoothed = smoothed.map { $0 * 0.5 + temperature * 0.5 } ?? temperature
            mood = Mood.next(from: mood, temperature: smoothed!)
            CATransaction.begin()
            CATransaction.setAnimationDuration(1.2)
            setHeat(smoothed!)
            CATransaction.commit()
        }
        if let cpu = sample.cpu {
            if cpu < 15 { quietSince = quietSince ?? now }
            // Between 15 and 25 a sleeping cat stays asleep, but an awake one does not doze off.
            if cpu >= 25 || (cpu >= 15 && pose != .asleep) { quietSince = nil }
        }
        let idle = quietSince.map { now.timeIntervalSince($0) >= 60 } ?? false
        let low = sample.battery?.isLow ?? false
        let next = Pose(mood: mood, batteryLow: low, idle: idle)
        guard next != pose || low != batteryLow else { return }
        pose = next
        batteryLow = low
        apply(animated: true)
    }

    /// Swaps the head. Mood and reactions go on.
    func become(_ new: Character) {
        guard new != character else { return }
        character = new
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        model = nil
        (head.sublayers ?? []).forEach { $0.removeFromSuperlayer() }
        [pantingMouth, gritMouth].forEach { mouth in (mouth.sublayers ?? []).forEach { $0.removeFromSuperlayer() } }
        (lids, eyes, sockets, shutLines, heartEyes) = ([], [], [], [], [])
        (blush, closedEyes, closedLids, brows, drops) = ([], [], [], [], [])
        planes = [:]
        neck.transform = CATransform3DIdentity
        head.transform = CATransform3DIdentity
        buildHead()
        setHeat(heat)
        CATransaction.commit()
        apply(animated: false)
    }

    // MARK: Building the face

    private func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: (x - Cat.crop.minX) * k, y: (y - Cat.crop.minY) * k)
    }

    private func buildHead() {
        look = character.model?.look
        neck.position = CGPoint(x: root.bounds.midX, y: root.bounds.midY + (look?.lower ?? 0))
        let size = CGSize(width: Cat.headWidth, height: Cat.crop.height * k)
        head.bounds = CGRect(origin: .zero, size: size)
        head.position = CGPoint(x: Cat.size.width / 2 + 2, y: Cat.size.height / 2 + 2)

        model = Head3D(character, width: Cat.headWidth)
        if let model {
            head.addSublayer(model.back)
        } else {
            let face = CALayer()
            for (target, picture) in [(face, character.picture), (hotFace, character.hotPicture)] {
                target.frame = head.bounds
                target.contents = picture.flatMap { NSImage(contentsOf: $0) }
                target.contentsGravity = .resize
                target.minificationFilter = .trilinear
                head.addSublayer(target)
            }
        }
        for part in [Head3D.Part.leftCheek, .rightCheek, .leftEye, .rightEye, .mouth] {
            let plane = CALayer()
            plane.anchorPoint = .zero
            plane.frame = head.bounds
            head.addSublayer(plane)
            planes[part] = plane
        }
        buildLids()
        buildClosedEyes()
        buildBrows()
        buildPantingMouth()
        buildGritMouth()
        buildDelight()
        if let model {
            // The cap and whiskers stay in front of the eyes and mouth.
            head.addSublayer(model.front)
            model.onTurn = { [weak self] in self?.turned($0) }
        }
        buildDrops()
        purr.string = character.sound
    }

    private func eyePlane(_ side: Int) -> CALayer { planes[side == 0 ? .leftEye : .rightEye]! }

    /// Keeps the drawn parts on the face while the model turns.
    private func turned(_ look: SIMD2<Float>) {
        guard let model else { return }
        for (part, plane) in planes { plane.setAffineTransform(model.transform(of: part, scale: Cat.headWidth / Head3D.photo.width)) }
        moveEyes(x: CGFloat(look.x), y: CGFloat(look.y))
        neck.transform = CATransform3DMakeTranslation(CGFloat(look.x) * 3, CGFloat(look.y) * 2, 0)
    }

    private func moveEyes(x: CGFloat, y: CGFloat) {
        for (side, eye) in eyes.enumerated() { eye.position = pt(mirrored(side, 632) + x * 27, 683 + y * 17) }
    }

    private func smoothClosedPath(_ points: [CGPoint]) -> CGPath {
        let path = CGMutablePath()
        let n = points.count
        path.move(to: points[0])
        for i in 0..<n {
            let p0 = points[(i + n - 1) % n], p1 = points[i], p2 = points[(i + 1) % n], p3 = points[(i + 2) % n]
            path.addCurve(to: p2,
                          control1: CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6),
                          control2: CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6))
        }
        path.closeSubpath()
        return path
    }

    private func mirrored(_ side: Int, _ x: CGFloat) -> CGFloat { side == 0 ? x : 1602 - x }

    private func buildLids() {
        let artwork = NSImage(contentsOf: character.picture)
        let outline: [(CGFloat, CGFloat)] = [(546, 652), (572, 626), (618, 610), (662, 614), (695, 641), (711, 685),
                                             (714, 730), (690, 744), (640, 757), (598, 748), (562, 718), (547, 684)]
        for side in 0...1 {
            let socket = CALayer()
            socket.frame = head.bounds
            let mask = CAShapeLayer()
            mask.path = smoothClosedPath(outline.map { pt(mirrored(side, $0.0 > 632 && !character.isMatchOn ? 632 + ($0.0 - 632) * 0.88 : $0.0), $0.1) })
            socket.mask = mask
            // A slightly larger copy of the eye, so it can move inside the socket without showing an edge.
            let eye = CALayer(), center = pt(mirrored(side, 632), 683)
            eye.contents = artwork
            eye.contentsGravity = .resize
            eye.minificationFilter = .trilinear
            eye.bounds = head.bounds
            eye.anchorPoint = CGPoint(x: center.x / head.bounds.width, y: center.y / head.bounds.height)
            eye.position = center
            eye.transform = CATransform3DMakeScale(1.28, 1.28, 1)
            socket.addSublayer(eye)
            eyes.append(eye)
            let lid = CALayer()
            lid.bounds = CGRect(x: 0, y: 0, width: 300 * k, height: 260 * k)
            lid.anchorPoint = CGPoint(x: 0.5, y: 1)
            lid.borderColor = NSColor(white: 0.08, alpha: 1).cgColor
            lid.borderWidth = 11 * k
            // Rounds the lid: dark under the cap, light toward the edge.
            let shade = CAGradientLayer()
            shade.frame = lid.bounds
            shade.colors = [NSColor(white: 0, alpha: 0.42).cgColor, NSColor(white: 0, alpha: 0.05).cgColor, NSColor(white: 1, alpha: 0.12).cgColor]
            shade.locations = [0.45, 0.8, 1]
            lid.insertSublayer(shade, at: 0)
            socket.addSublayer(lid)
            eyePlane(side).addSublayer(socket)
            sockets.append(socket)
            lids.append(lid)
        }
    }

    /// Covers each eye, dark rim included, with fur and draws the line of a shut eye on it.
    private func buildClosedEyes() {
        for side in 0...1 {
            let closed = CALayer()
            closed.frame = head.bounds
            eyePlane(side).addSublayer(closed)
            closedEyes.append(closed)
            let fur = CAShapeLayer()
            fur.path = smoothClosedPath([(522, 640), (570, 606), (630, 596), (690, 618), (722, 672), (724, 738), (680, 762), (620, 768), (560, 742), (532, 696)]
                .map { pt(mirrored(side, $0.0), $0.1) })
            // A glow in the fur color softens the edge of the patch.
            fur.shadowOffset = .zero
            fur.shadowRadius = 1.5
            fur.shadowOpacity = 1
            if model == nil { closed.addSublayer(fur) }
            closedLids.append(fur)
            let line = shape(shutLine(side, happy: false), fill: .clear, stroke: NSColor(white: look?.ink ?? 0.1, alpha: 1), width: 15)
            closed.addSublayer(line)
            shutLines.append(line)
        }
    }

    /// Curves down for sleep and up for joy.
    private func shutLine(_ side: Int, happy: Bool) -> CGPath {
        let line = CGMutablePath()
        if happy {
            line.move(to: pt(mirrored(side, 544), 716))
            line.addCurve(to: pt(mirrored(side, 712), 722), control1: pt(mirrored(side, 580), 634), control2: pt(mirrored(side, 680), 636))
        } else {
            line.move(to: pt(mirrored(side, 540), 682))
            line.addCurve(to: pt(mirrored(side, 712), 706), control1: pt(mirrored(side, 576), 744), control2: pt(mirrored(side, 668), 756))
        }
        return line
    }

    private func buildBrows() {
        for side in 0...1 {
            let shape = CAShapeLayer()
            shape.path = smoothClosedPath([(528, 588), (560, 578), (650, 610), (752, 668), (756, 700), (728, 702), (640, 652), (550, 618)]
                .map { pt(mirrored(side, $0.0), $0.1) })
            let light = look.map { $0.ink > 0.5 } ?? false
            shape.fillColor = (light ? NSColor(white: 0.85, alpha: 1) : NSColor(red: 0.20, green: 0.09, blue: 0.09, alpha: 1)).cgColor
            eyePlane(side).addSublayer(shape)
            brows.append(shape)
        }
    }

    private func shape(_ path: CGPath, fill: NSColor, stroke: NSColor? = nil, width: CGFloat = 0) -> CAShapeLayer {
        let result = CAShapeLayer()
        result.path = path
        result.fillColor = fill.cgColor
        result.strokeColor = stroke?.cgColor
        result.lineWidth = width * k
        result.lineJoin = .round
        result.lineCap = .round
        return result
    }

    private func buildPantingMouth() {
        pantingMouth.bounds = head.bounds
        let top = pt(801, 868)
        pantingMouth.anchorPoint = CGPoint(x: top.x / head.bounds.width, y: top.y / head.bounds.height)
        pantingMouth.position = CGPoint(x: top.x, y: top.y + (look?.mouth ?? 0) * k)
        let mouth = CGMutablePath()
        mouth.move(to: pt(722, 910))
        mouth.addQuadCurve(to: pt(801, 868), control: pt(775, 906))
        mouth.addQuadCurve(to: pt(880, 910), control: pt(827, 906))
        mouth.addCurve(to: pt(801, 1004), control1: pt(876, 970), control2: pt(845, 1004))
        mouth.addCurve(to: pt(722, 910), control1: pt(757, 1004), control2: pt(726, 970))
        mouth.closeSubpath()
        let line = NSColor(red: 0.16, green: 0.05, blue: 0.06, alpha: 1)
        pantingMouth.addSublayer(shape(mouth, fill: NSColor(red: 0.36, green: 0.07, blue: 0.10, alpha: 1), stroke: line, width: 9))
        let tongue = CGPath(roundedRect: CGRect(origin: pt(757, 934), size: CGSize(width: 88 * k, height: 92 * k)),
                            cornerWidth: 40 * k, cornerHeight: 40 * k, transform: nil)
        let tongueLayer = shape(tongue, fill: NSColor(red: 0.96, green: 0.47, blue: 0.52, alpha: 1), stroke: line, width: 6)
        pantingMouth.addSublayer(tongueLayer)
        let crease = CGMutablePath()
        crease.move(to: pt(801, 950)); crease.addLine(to: pt(801, 988))
        pantingMouth.addSublayer(shape(crease, fill: .clear, stroke: NSColor(red: 0.76, green: 0.27, blue: 0.34, alpha: 1), width: 6))
        planes[.mouth]!.addSublayer(pantingMouth)
    }

    private func buildGritMouth() {
        gritMouth.frame = head.bounds.offsetBy(dx: 0, dy: (look?.mouth ?? 0) * k)
        let mouth = CGMutablePath()
        mouth.move(to: pt(676, 938))
        mouth.addQuadCurve(to: pt(801, 872), control: pt(715, 876))
        mouth.addQuadCurve(to: pt(926, 938), control: pt(887, 876))
        mouth.addQuadCurve(to: pt(801, 946), control: pt(890, 962))
        mouth.addQuadCurve(to: pt(676, 938), control: pt(712, 962))
        mouth.closeSubpath()
        let line = NSColor(red: 0.16, green: 0.05, blue: 0.06, alpha: 1)
        gritMouth.addSublayer(shape(mouth, fill: .white, stroke: line, width: 12))
        let gaps = CGMutablePath()
        for x in stride(from: CGFloat(721), through: 881, by: 40) {
            gaps.move(to: pt(x, 896)); gaps.addLine(to: pt(x, 946))
        }
        gaps.move(to: pt(700, 921)); gaps.addLine(to: pt(902, 921))
        gritMouth.addSublayer(shape(gaps, fill: .clear, stroke: line, width: 6))
        planes[.mouth]!.addSublayer(gritMouth)
    }

    private func buildDrops() {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 5, y: 0))
        path.addCurve(to: CGPoint(x: 5, y: 15), control1: CGPoint(x: 7, y: 5), control2: CGPoint(x: 15, y: 15))
        path.addCurve(to: CGPoint(x: 5, y: 0), control1: CGPoint(x: -5, y: 15), control2: CGPoint(x: 3, y: 5))
        // Resting places, used as they are when Reduce Motion is on.
        for place in [pt(1160, 640), pt(440, 660), pt(800, 545)] {
            let drop = CAShapeLayer()
            drop.path = path
            drop.bounds = CGRect(x: 0, y: 0, width: 10, height: 15)
            drop.position = place
            drop.transform = CATransform3DMakeScale(0.75, 0.75, 1)
            drop.fillColor = NSColor(red: 0.45, green: 0.80, blue: 1, alpha: 1).cgColor
            drop.strokeColor = NSColor(red: 0.08, green: 0.36, blue: 0.62, alpha: 1).cgColor
            drop.lineWidth = 0.8
            let shine = CAShapeLayer()
            shine.path = CGPath(ellipseIn: CGRect(x: 2.4, y: 8.5, width: 2.4, height: 3.6), transform: nil)
            shine.fillColor = NSColor.white.cgColor
            drop.addSublayer(shine)
            head.addSublayer(drop)
            drops.append(drop)
        }
    }

    private func buildSteam() {
        for index in 0..<6 {
            let puff = CALayer()
            let left = index % 2 == 0
            puff.bounds = CGRect(x: 0, y: 0, width: 10, height: 10)
            puff.cornerRadius = 5
            puff.backgroundColor = NSColor(white: 0.97, alpha: 1).cgColor
            puff.borderColor = NSColor(white: 0.62, alpha: 1).cgColor
            puff.borderWidth = 0.8
            let step = CGFloat(index / 2)
            puff.position = CGPoint(x: left ? 24 - step * 6 : 104 + step * 6, y: 26 - step * 7)
            puff.transform = CATransform3DMakeScale(0.6 + step * 0.25, 0.6 + step * 0.25, 1)
            root.addSublayer(puff)
            puffs.append(puff)
        }
    }

    private func buildSnores() {
        for index in 0..<3 {
            let letter = CATextLayer(), size = 10 + CGFloat(index) * 3
            letter.string = "z"
            letter.font = NSFont.systemFont(ofSize: size, weight: .bold)
            letter.fontSize = size
            letter.alignmentMode = .center
            letter.foregroundColor = NSColor.white.cgColor
            // Keeps the letter visible on themes with a bright shape behind the cat.
            letter.shadowOpacity = 0.9
            letter.shadowRadius = 1.5
            letter.shadowOffset = .zero
            letter.bounds = CGRect(x: 0, y: 0, width: 14, height: 20)
            letter.position = CGPoint(x: 100 + CGFloat(index) * 7, y: 28 - CGFloat(index) * 9)
            root.addSublayer(letter)
            snores.append(letter)
        }
    }

    private static let heartPath: CGPath = {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 7, y: 13))
        path.addCurve(to: CGPoint(x: 7, y: 3.5), control1: CGPoint(x: -4, y: 6), control2: CGPoint(x: 3, y: -3))
        path.addCurve(to: CGPoint(x: 7, y: 13), control1: CGPoint(x: 11, y: -3), control2: CGPoint(x: 18, y: 6))
        return path
    }()

    /// Blushing cheeks, hearts for eyes and the purring sound, for a cat that is petted a lot.
    private func buildDelight() {
        for side in 0...1 {
            let cheek = CAGradientLayer()
            cheek.type = .radial
            cheek.colors = [0.85, 0].map { NSColor(srgbRed: 1, green: 0.32, blue: 0.42, alpha: $0).cgColor }
            cheek.startPoint = CGPoint(x: 0.5, y: 0.5)
            cheek.endPoint = CGPoint(x: 1, y: 1)
            cheek.bounds = CGRect(x: 0, y: 0, width: 27, height: 17)
            cheek.position = pt(mirrored(side, 566), 822)
            planes[side == 0 ? .leftCheek : .rightCheek]!.addSublayer(cheek)
            blush.append(cheek)

            let eye = CALayer(), red = CAShapeLayer(), shine = CALayer()
            eye.bounds = CGRect(x: 0, y: 0, width: 14, height: 14)
            eye.position = pt(mirrored(side, 632), 684)
            eye.transform = CATransform3DMakeScale(1.45, 1.45, 1)
            red.path = Cat.heartPath
            red.fillColor = NSColor(srgbRed: 1, green: 0.18, blue: 0.36, alpha: 1).cgColor
            red.strokeColor = NSColor(srgbRed: 0.45, green: 0, blue: 0.12, alpha: 1).cgColor
            red.lineWidth = 0.7
            shine.frame = CGRect(x: 2.8, y: 3, width: 3, height: 2.4)
            shine.cornerRadius = 1.2
            shine.backgroundColor = NSColor(white: 1, alpha: 0.9).cgColor
            eye.addSublayer(red)
            eye.addSublayer(shine)
            eyePlane(side).addSublayer(eye)
            heartEyes.append(eye)
        }
        purr.font = NSFont.systemFont(ofSize: 11, weight: .heavy)
        purr.fontSize = 11
        purr.foregroundColor = NSColor.white.cgColor
        purr.shadowOpacity = 0.95
        purr.shadowRadius = 1.5
        purr.shadowOffset = .zero
        purr.alignmentMode = .center
        purr.bounds = CGRect(x: 0, y: 0, width: 46, height: 15)
        purr.position = CGPoint(x: 100, y: 92)
        purr.opacity = 0
    }

    private func buildHearts() {
        root.addSublayer(purr)
        for place in [CGPoint(x: 18, y: 24), CGPoint(x: 108, y: 20), CGPoint(x: 98, y: 38), CGPoint(x: 12, y: 58), CGPoint(x: 114, y: 60), CGPoint(x: 62, y: 16)] {
            let heart = CAShapeLayer()
            heart.path = Cat.heartPath
            heart.bounds = CGRect(x: 0, y: 0, width: 14, height: 14)
            heart.position = place
            heart.fillColor = NSColor(srgbRed: 1, green: 0.25, blue: 0.40, alpha: 1).cgColor
            // The white edge keeps it visible on red and pink themes.
            heart.strokeColor = NSColor.white.cgColor
            heart.lineWidth = 1.2
            heart.opacity = 0
            root.addSublayer(heart)
            hearts.append(heart)
        }
    }

    private func buildBatteryBadge() {
        let red = NSColor.systemRed.cgColor
        batteryBadge.bounds = CGRect(x: 0, y: 0, width: 21, height: 11)
        batteryBadge.position = CGPoint(x: 19, y: 14)
        let shell = CALayer(), tip = CALayer(), charge = CALayer()
        shell.frame = CGRect(x: 0, y: 0, width: 19, height: 11)
        shell.cornerRadius = 3
        shell.borderWidth = 1.2
        shell.borderColor = NSColor.white.cgColor
        tip.frame = CGRect(x: 19.5, y: 3.5, width: 1.5, height: 4)
        tip.backgroundColor = NSColor.white.cgColor
        charge.frame = CGRect(x: 2.5, y: 2.5, width: 4, height: 6)
        charge.cornerRadius = 1
        charge.backgroundColor = red
        [shell, tip, charge].forEach(batteryBadge.addSublayer)
        batteryBadge.shadowOpacity = 0.9
        batteryBadge.shadowRadius = 1.5
        batteryBadge.shadowOffset = .zero
        root.addSublayer(batteryBadge)
    }

    // MARK: Reactions

    /// One pat, from a click or the menu. Several in a row count as stroking.
    func pet() {
        affection += 260
        react(holding: 2.4)
    }

    /// The mouse moved over the head. Only rubbing counts: passing by to open the card does not.
    func stroke(at point: CGPoint, now: Date = Date()) {
        guard let last = lastStroke, now.timeIntervalSince(last.time) < 0.6 else {
            // Affection fades during a pause instead of stopping at once.
            let pause = lastStroke.map { now.timeIntervalSince($0.time) } ?? 60
            affection = max(0, affection - pause * 160)
            lastStroke = (point, .zero, now)
            return
        }
        let step = CGVector(dx: point.x - last.point.x, dy: point.y - last.point.y), length = hypot(step.dx, step.dy)
        guard length >= 3 else { return }
        lastStroke = (point, step, now)
        affection += length
        // Back and forth, or an uninterrupted long rub.
        let turned = step.dx * last.direction.dx + step.dy * last.direction.dy < 0
        if act == .petted || (turned && affection > 60) || affection > 260 { react(holding: 1.3) }
    }

    /// Purrs, or shakes its head when it is too hot to be touched. Wakes a sleeping cat.
    private func react(holding duration: Double) {
        quietSince = nil
        if pose == .asleep { pose = batteryLow ? .weak : .calm }
        guard pose != .angry else {
            affection = 0
            if act != .refusing { start(.refusing, for: 0.9) }
            return
        }
        affection = min(affection, 2600)
        let level = affection > 1700 ? 3 : affection > 700 ? 2 : 1
        if act == .petted, level <= delight { return holdAct(for: duration) }
        delight = act == .petted ? level : max(1, level)
        start(.petted, for: duration)
    }

    func yawn() {
        guard act == nil, pose == .calm || pose == .warm, !reduceMotion else { return }
        start(.yawning, for: 2)
    }

    /// Between 22.00 and 05.00, every few minutes.
    private func yawnIfLate(now: Date = Date()) {
        let hour = Calendar.current.component(.hour, from: now)
        guard hour >= 22 || hour < 5, now >= nextYawn else { return }
        nextYawn = now.addingTimeInterval(.random(in: 120...300))
        yawn()
    }

    private func start(_ new: Act, for duration: Double) {
        act = new
        apply(animated: true)
        holdAct(for: duration)
    }

    private func holdAct(for duration: Double) {
        actEnd?.cancel()
        let end = DispatchWorkItem { [weak self] in
            self?.act = nil
            self?.delight = 0
            self?.apply(animated: true)
        }
        actEnd = end
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: end)
    }

    /// Turns head and eyes. `x` and `y` run from -1 to 1; y grows downward.
    func look(x: CGFloat, y: CGFloat) {
        if let model { return model.turn(toX: x, y: y) }
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.22)
        CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeOut))
        moveEyes(x: x, y: y)
        var turn = CATransform3DIdentity
        turn.m34 = -1 / 300
        turn = CATransform3DTranslate(turn, x * 9, y * 6, 0)
        turn = CATransform3DRotate(turn, x * 0.3, 0, 1, 0)
        turn = CATransform3DRotate(turn, -y * 0.2, 1, 0, 0)
        turn = CATransform3DRotate(turn, x * y * 0.12, 0, 0, 1)
        neck.transform = turn
        CATransaction.commit()
    }

    // MARK: Expressions

    private func setHeat(_ temperature: Double) {
        heat = temperature
        let heat = min(1, max(0, (temperature - 60) / 37))
        hotFace.opacity = Float(heat)
        model?.warm(to: heat)
        func fur(_ parts: [CGFloat]?, _ usual: [CGFloat]) -> NSColor {
            let c = parts ?? usual
            return NSColor(srgbRed: c[0], green: c[1], blue: c[2], alpha: 1)
        }
        let cold = fur(look?.fur, [0.55, 0.55, 0.56]), hot = fur(look?.furHot, [0.72, 0.20, 0.17])
        let color = cold.blended(withFraction: heat, of: hot)!.cgColor
        lids.forEach { $0.backgroundColor = color }
        closedLids.forEach { $0.fillColor = color; $0.shadowColor = color }
    }

    /// Height of the lid edge at the middle of the eye, and its slant (positive = inner corner lower).
    private var lidPose: (y: CGFloat, slant: CGFloat) {
        switch pose {
        case .calm: return (600, 0)
        case .warm: return (636, 0)
        case .hot: return (672, -0.16)
        case .angry: return (658, 0.42)
        case .weak: return (694, -0.2)
        case .asleep: return (770, 0)
        }
    }

    private var tilt: CGFloat {
        switch pose {
        case .weak: return 0.11
        case .asleep: return -0.07
        default: return 0
        }
    }

    private func apply(animated: Bool) {
        CATransaction.begin()
        CATransaction.setDisableActions(!animated)
        CATransaction.setAnimationDuration(0.5)
        for (side, lid) in lids.enumerated() {
            lid.position = pt(mirrored(side, 632), lidPose.y)
            lid.transform = CATransform3DMakeRotation(side == 0 ? lidPose.slant : -lidPose.slant, 0, 0, 1)
        }
        head.transform = CATransform3DMakeRotation(tilt, 0, 0, 1)
        let shut = act == .petted || act == .yawning || pose == .asleep
        closedEyes.forEach { $0.opacity = shut ? 1 : 0 }
        if let model {
            // The model has its own fur for a shut eye; only the line is drawn.
            model.shutEyes(shut, animated: animated)
            sockets.forEach { $0.opacity = shut ? 0 : 1 }
        }
        let inLove = act == .petted && delight == 3
        for (side, line) in shutLines.enumerated() {
            line.path = shutLine(side, happy: act == .petted)
            line.opacity = inLove ? 0 : 1
        }
        heartEyes.forEach { $0.opacity = inLove ? 1 : 0 }
        blush.forEach { $0.opacity = act == .petted && delight >= 2 ? 1 : 0 }
        purr.opacity = act == .petted && delight >= 2 ? 1 : 0
        brows.forEach { $0.opacity = pose == .angry ? 1 : 0 }
        pantingMouth.opacity = act == .yawning || inLove || (pose == .hot && act == nil) ? 1 : 0
        gritMouth.opacity = pose == .angry ? 1 : 0
        let dropCount: Int
        switch pose {
        case .warm: dropCount = 1
        case .hot: dropCount = 3
        case .angry: dropCount = 2
        case .calm, .weak, .asleep: dropCount = 0
        }
        for (index, drop) in drops.enumerated() { drop.opacity = index < dropCount ? 1 : 0 }
        // The battery badge takes the place of the steam on the left.
        for (index, puff) in puffs.enumerated() { puff.opacity = pose == .angry && !(batteryLow && index % 2 == 0) ? 0.95 : 0 }
        snores.forEach { $0.opacity = pose == .asleep ? 1 : 0 }
        for (index, heart) in hearts.enumerated() { heart.opacity = act == .petted && index < [0, 2, 4, 6][delight] ? 1 : 0 }
        batteryBadge.opacity = batteryLow ? 1 : 0
        CATransaction.commit()
        startLoops()
    }

    private func loop(_ keyPath: String, _ values: [Any], _ times: [NSNumber]) -> CAKeyframeAnimation {
        let animation = CAKeyframeAnimation(keyPath: keyPath)
        animation.values = values
        animation.keyTimes = times
        return animation
    }

    private func run(_ animations: [CAAnimation], on layer: CALayer, duration: Double, delay: Double = 0) {
        let group = CAAnimationGroup()
        group.animations = animations
        group.duration = duration
        group.repeatCount = .infinity
        group.timeOffset = delay
        // The widget reports load, so it must not add much of its own.
        if #available(macOS 12, *) { group.preferredFrameRateRange = CAFrameRateRange(minimum: 10, maximum: 24, preferred: 20) }
        for animation in animations {
            animation.duration = duration
            if #available(macOS 12, *) { animation.preferredFrameRateRange = group.preferredFrameRateRange }
        }
        layer.add(group, forKey: "mood")
    }

    private func startLoops() {
        let moving: [[CALayer]] = [[head, pantingMouth, batteryBadge, purr], drops, puffs, snores, hearts, heartEyes]
        moving.joined().forEach { $0.removeAnimation(forKey: "mood") }
        guard !reduceMotion else { return }

        for (index, drop) in drops.enumerated() where drop.opacity > 0 {
            run([loop("transform.translation.y", [0, 0, 16, 19], [0, 0.25, 0.85, 1]),
                 loop("opacity", [0, 1, 1, 0], [0, 0.15, 0.8, 1])],
                on: drop, duration: 2.4, delay: Double(index) * 0.8)
        }
        if batteryLow {
            run([loop("opacity", [1, 0.35, 1], [0, 0.5, 1])], on: batteryBadge, duration: 1.6)
        }
        switch act {
        case .petted:
            let lean = [0, 0.06, 0.09, 0.13][delight], beat = [0, 1.2, 1.0, 0.7][delight]
            var moves = [loop("transform.rotation.z", [tilt, tilt - lean, tilt + lean, tilt], [0, 0.25, 0.75, 1])]
            if delight == 3 { moves.append(loop("transform.translation.y", [0, -4, 0, -4, 0], [0, 0.25, 0.5, 0.75, 1])) }
            run(moves, on: head, duration: beat)
            if delight >= 2 {
                run([loop("transform.translation.x", [-1.2, 1.2, -1.2], [0, 0.5, 1])], on: purr, duration: 0.16)
            }
            for eye in heartEyes where delight == 3 { run([loop("transform.scale", [1.3, 1.65, 1.3], [0, 0.4, 1])], on: eye, duration: 0.6) }
            for (index, heart) in hearts.enumerated() where heart.opacity > 0 {
                let start = heart.position
                run([loop("position", [CGPoint(x: start.x, y: start.y + 10), CGPoint(x: start.x + (index == 0 ? -5 : 5), y: start.y - 14)], [0, 1]),
                     loop("transform.scale", [0.4, 1, 0.9], [0, 0.3, 1]),
                     loop("opacity", [0, 1, 1, 0], [0, 0.2, 0.7, 1])], on: heart, duration: 1.2, delay: Double(index) * 0.37)
            }
            return
        case .refusing:
            run([loop("transform.translation.x", [0, -4, 4, -4, 4, 0], [0, 0.17, 0.39, 0.61, 0.83, 1])], on: head, duration: 0.9)
            return
        case .yawning:
            // A low mouth has less chin below it.
            let yawn = (look?.mouth ?? 0) > 20 ? 0.95 : 1.3
            run([loop("transform.scale", [0.2, yawn, yawn, 0.2], [0, 0.35, 0.7, 1])], on: pantingMouth, duration: 2)
            run([loop("transform.rotation.z", [0, -0.07, -0.07, 0], [0, 0.35, 0.7, 1])], on: head, duration: 2)
            return
        case nil: break
        }
        if pose == .asleep {
            run([loop("transform.scale.y", [1, 1.025, 1], [0, 0.45, 1])], on: head, duration: 3.6)
            for (index, letter) in snores.enumerated() {
                run([loop("position", [CGPoint(x: 98, y: 30), CGPoint(x: 116, y: 8)], [0, 1]),
                     loop("opacity", [0, 1, 0], [0, 0.3, 1])], on: letter, duration: 3.6, delay: Double(index) * 1.2)
            }
        }
        if pose == .hot {
            run([loop("transform.scale.y", [1, 0.78, 1], [0, 0.5, 1])], on: pantingMouth, duration: 0.7)
        }
        if pose == .angry {
            run([loop("transform.translation.x", [0, -1.2, 1.2, -1.2, 1.2, -0.8, 0, 0], [0, 0.04, 0.09, 0.14, 0.19, 0.24, 0.28, 1])],
                on: head, duration: 1.8)
            for (index, puff) in puffs.enumerated() where puff.opacity > 0 {
                let direction: CGFloat = index % 2 == 0 ? -1 : 1
                let start = CGPoint(x: direction < 0 ? 24 : 104, y: 26)
                let end = CGPoint(x: start.x + direction * 14, y: 9)
                run([loop("position", [start, end], [0, 1]),
                     loop("transform.scale", [0.3, 1.15], [0, 1]),
                     loop("opacity", [0, 0.95, 0], [0, 0.25, 1])],
                    on: puff, duration: 1.5, delay: Double(index / 2) * 0.5)
            }
        }
    }

    private func blink() {
        guard !reduceMotion, act == nil, pose != .angry, pose != .asleep else { return }
        for (side, lid) in lids.enumerated() {
            let open = lid.position.y
            let animation = loop("position.y", [open, pt(mirrored(side, 632), 772).y, open], [0, 0.45, 1])
            animation.duration = 0.22
            lid.add(animation, forKey: "blink")
        }
    }
}
