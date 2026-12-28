import AppKit
// Cuts the pages made by build.py into cropped layers: cut <plan.json> <output folder>
let W = 764, H = 452
let plan = try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))) as! [[String: Any]]
let out = CommandLine.arguments[2]
var pages: [String: CGImage] = [:]
func save(_ image: CGImage, _ path: String) { try! NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path)) }
func pixels(_ image: CGImage, _ w: Int, _ h: Int) -> CGContext {
    let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.interpolationQuality = .high; c.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h)); return c
}
for item in plan {
    let page = item["page"] as! String, col = item["col"] as! Int, mode = item["mode"] as! String, dir = out + "/" + (item["id"] as! String)
    if pages[page] == nil { pages[page] = NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: page)))!.cgImage! }
    try! FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    for old in try! FileManager.default.contentsOfDirectory(atPath: dir) where old.hasPrefix(mode) { try! FileManager.default.removeItem(atPath: dir + "/" + old) }
    func cell(_ row: Int) -> CGImage { pages[page]!.cropping(to: CGRect(x: col * W, y: row * H, width: W, height: H))! }
    save(pixels(cell(0), 382, 226).makeImage()!, "\(dir)/\(mode)-thumb.png")
    save(cell(0), "\(dir)/\(mode)-still.png")
    var layers: [[String: Any]] = []
    for (n, info) in (item["layers"] as! [Any]).enumerated() {
        let c = pixels(cell(n + 1), W, H), p = c.data!.assumingMemoryBound(to: UInt8.self)
        var x0 = W, y0 = H, x1 = -1, y1 = -1
        for y in 0..<H { for x in 0..<W where p[(y * W + x) * 4 + 3] > 2 { x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) } }
        guard x1 >= 0 else { print("empty layer", dir, mode, n); continue }
        // Even edges, so every layer lands on whole points.
        x0 -= x0 % 2; y0 -= y0 % 2
        let r = CGRect(x: x0, y: y0, width: min(W, (x1 + 2) / 2 * 2) - x0, height: min(H, (y1 + 2) / 2 * 2) - y0)
        let file = "\(mode)-\(n).png"
        save(c.makeImage()!.cropping(to: r)!, dir + "/" + file)
        var l: [String: Any] = ["file": file, "frame": [r.minX / 2, r.minY / 2, r.width / 2, r.height / 2]]
        if let info = info as? [String: Any] { for k in ["anims", "pivot", "hot", "clip"] { if let v = info[k], !(v is NSNull) { l[k] = v } } }
        layers.append(l)
    }
    try! JSONSerialization.data(withJSONObject: layers, options: [.sortedKeys]).write(to: URL(fileURLWithPath: "\(dir)/\(mode).json"))
}
