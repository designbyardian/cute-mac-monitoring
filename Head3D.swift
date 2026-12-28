import AppKit
import Metal
import QuartzCore
import simd

/// An animal's head as a 3D model. It is drawn only while something changes, so a still head costs nothing.
/// The colors already hold the light of the original artwork.
final class Head3D {
    /// Pixels of `head.png`, the picture the model was fitted to.
    static let photo = CGSize(width: 618, height: 507)
    private static let margin: CGFloat = 60
    /// How far the head turns at most, in radians.
    private static let reach = SIMD2<Float>(0.44, 0.24)

    /// A flat piece of the face. What is drawn on it follows the head.
    enum Part: String, CaseIterable { case leftEye, rightEye, mouth, leftCheek, rightCheek }
    private let planes: [String: [SIMD3<Float>]]

    /// The whole head, and in front of the drawn face only the cap and whiskers.
    let back = CAMetalLayer(), front = CAMetalLayer()
    /// Called after each step of a turn with the current look, -1 to 1.
    var onTurn: ((SIMD2<Float>) -> Void)?

    private struct Uniforms { var turn: SIMD4<Float>, heat: Float, frontOnly: Float, shut: Float, pad: Float = 0 }
    private let queue: MTLCommandQueue, pipeline: MTLRenderPipelineState, depthState: MTLDepthStencilState
    private let vertices: MTLBuffer, indices: MTLBuffer, indexCount: Int, color: MTLTexture, depth: MTLTexture
    private var look = SIMD2<Float>.zero, targetLook = SIMD2<Float>.zero
    private var heat: Float = 0, targetHeat: Float = 0
    private var shut: Float = 0, targetShut: Float = 0
    private var timer: Timer?, last = CACurrentMediaTime()

    /// `width` is the width of the picture on screen, in points. Nil without a usable GPU.
    init?(_ character: Character, width: CGFloat) {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(), let source = character.model,
              let data = try? Data(contentsOf: source.url), data.count > 8 else { return nil }
        let counts = data.withUnsafeBytes { [Int($0.loadUnaligned(fromByteOffset: 0, as: UInt32.self)), Int($0.loadUnaligned(fromByteOffset: 4, as: UInt32.self))] }
        let size = counts[0] * 24
        guard data.count == 8 + size + counts[1] * 4 else { return nil }
        let buffers = data.withUnsafeBytes { raw in
            (device.makeBuffer(bytes: raw.baseAddress! + 8, length: size), device.makeBuffer(bytes: raw.baseAddress! + 8 + size, length: counts[1] * 4))
        }
        guard let vertices = buffers.0, let indices = buffers.1, let library = try? device.makeLibrary(source: Head3D.shader, options: nil) else { return nil }

        let scale = width / Head3D.photo.width, m = Head3D.margin
        let frame = CGRect(x: -m * scale, y: -m * scale, width: (Head3D.photo.width + 2 * m) * scale, height: (Head3D.photo.height + 2 * m) * scale)
        // Twice the pixels of a Retina screen: the model is finer than a pixel and would shimmer otherwise.
        let pixels = CGSize(width: (frame.width * 4).rounded(), height: (frame.height * 4).rounded())
        for layer in [back, front] {
            layer.device = device
            layer.pixelFormat = .bgra8Unorm
            layer.isOpaque = false
            layer.frame = frame
            layer.drawableSize = pixels
            // Keeps the model in step with the eyes and mouth, which are ordinary layers.
            layer.presentsWithTransaction = true
        }

        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "headVertex")
        descriptor.fragmentFunction = library.makeFunction(name: "headFragment")
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        descriptor.colorAttachments[0].isBlendingEnabled = true
        descriptor.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSource1Color
        descriptor.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSource1Alpha
        descriptor.depthAttachmentPixelFormat = .depth32Float
        descriptor.rasterSampleCount = 4
        let depthDescriptor = MTLDepthStencilDescriptor()
        depthDescriptor.depthCompareFunction = .less
        depthDescriptor.isDepthWriteEnabled = true
        func texture(_ format: MTLPixelFormat) -> MTLTexture? {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: Int(pixels.width), height: Int(pixels.height), mipmapped: false)
            d.textureType = .type2DMultisample
            d.sampleCount = 4
            d.storageMode = .private
            d.usage = .renderTarget
            return device.makeTexture(descriptor: d)
        }
        guard let pipeline = try? device.makeRenderPipelineState(descriptor: descriptor), let depthState = device.makeDepthStencilState(descriptor: depthDescriptor),
              let color = texture(.bgra8Unorm), let depth = texture(.depth32Float) else { return nil }
        planes = source.look.planes
        (self.queue, self.vertices, self.indices, self.indexCount) = (queue, vertices, indices, counts[1])
        (self.pipeline, self.depthState, self.color, self.depth) = (pipeline, depthState, color, depth)
        draw()
    }

    deinit { timer?.invalidate() }

    // MARK: Movement

    func turn(toX x: CGFloat, y: CGFloat) {
        targetLook = [Float(x), Float(y)]
        start()
    }

    func warm(to value: Double) {
        targetHeat = Float(value)
        start()
    }

    func shutEyes(_ value: Bool, animated: Bool) {
        targetShut = value ? 1 : 0
        if !animated { shut = targetShut; draw() }
        start()
    }

    private func start() {
        guard timer == nil, look != targetLook || heat != targetHeat || shut != targetShut else { return }
        last = CACurrentMediaTime()
        let timer = Timer(timeInterval: 1 / 60, repeats: true) { [weak self] _ in self?.step() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func step() {
        let now = CACurrentMediaTime(), passed = Float(min(now - last, 0.1))
        last = now
        look += (targetLook - look) * (1 - exp(-passed / 0.08))
        heat += (targetHeat - heat) * (1 - exp(-passed / 0.4))
        if simd_reduce_max(abs(targetLook - look)) < 0.004 { look = targetLook }
        shut += (targetShut - shut) * (1 - exp(-passed / 0.08))
        if abs(targetShut - shut) < 0.01 { shut = targetShut }
        if abs(targetHeat - heat) < 0.004 { heat = targetHeat }
        if look == targetLook, heat == targetHeat, shut == targetShut {
            timer?.invalidate()
            timer = nil
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        draw()
        onTurn?(look)
        CATransaction.commit()
    }

    // MARK: Geometry

    /// Sine and cosine of the turn to the side, then of the nod.
    private var angles: SIMD4<Float> {
        let a = look * Head3D.reach
        return [sin(a.x), cos(a.x), sin(a.y), cos(a.y)]
    }

    /// Same as `place` in the shader: a point of the model to a pixel of the picture.
    private static func place(_ p: SIMD3<Float>, _ t: SIMD4<Float>) -> CGPoint {
        let y = p.y * t.w - p.z * t.z, z = p.y * t.z + p.z * t.w
        let q = SIMD3<Float>(p.x * t.y - y * t.x, p.x * t.x + y * t.y, z), k = 3.86 / (3.86 + q.y)
        return CGPoint(x: CGFloat(q.x * k * 276 + 315.7), y: CGFloat(-q.z * k * 272 + 253.8 + 64 * q.y))
    }

    /// Moves a drawing made for the straight head to where that part of the face is now. `scale` is points per pixel.
    func transform(of part: Part, scale: CGFloat) -> CGAffineTransform {
        guard let corners = planes[part.rawValue], corners.count == 3 else { return .identity }
        func frame(_ t: SIMD4<Float>) -> CGAffineTransform {
            let p = corners.map { Head3D.place($0, t) }
            return CGAffineTransform(a: p[1].x - p[0].x, b: p[1].y - p[0].y, c: p[2].x - p[0].x, d: p[2].y - p[0].y, tx: p[0].x, ty: p[0].y)
        }
        let points = CGAffineTransform(scaleX: scale, y: scale)
        return points.inverted().concatenating(frame([0, 1, 0, 1]).inverted()).concatenating(frame(angles)).concatenating(points)
    }

    // MARK: Drawing

    private func draw() {
        guard let commands = queue.makeCommandBuffer() else { return }
        var drawables: [CAMetalDrawable] = []
        for layer in [back, front] {
            guard let drawable = layer.nextDrawable() else { return }
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = color
            pass.colorAttachments[0].resolveTexture = drawable.texture
            pass.colorAttachments[0].loadAction = .clear
            pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
            pass.colorAttachments[0].storeAction = .multisampleResolve
            pass.depthAttachment.texture = depth
            pass.depthAttachment.loadAction = .clear
            pass.depthAttachment.clearDepth = 1
            pass.depthAttachment.storeAction = .dontCare
            guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return }
            var uniforms = Uniforms(turn: angles, heat: heat, frontOnly: layer === front ? 1 : 0, shut: shut)
            encoder.setRenderPipelineState(pipeline)
            encoder.setDepthStencilState(depthState)
            encoder.setVertexBuffer(vertices, offset: 0, index: 0)
            encoder.setVertexBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 1)
            encoder.drawIndexedPrimitives(type: .triangle, indexCount: indexCount, indexType: .uint32, indexBuffer: indices, indexBufferOffset: 0)
            encoder.endEncoding()
            drawables.append(drawable)
        }
        commands.commit()
        commands.waitUntilScheduled()
        drawables.forEach { $0.present() }
    }

    private static let shader = """
    #include <metal_stdlib>
    using namespace metal;
    struct Vertex { packed_float3 position; uchar4 cold; uchar4 hot; uchar4 lid; };
    struct Uniforms { float4 turn; float heat; float frontOnly; float shut; float pad; };
    struct Point { float4 position [[position]]; float3 color; float shown; float cover; };

    vertex Point headVertex(uint id [[vertex_id]], const device Vertex *vertices [[buffer(0)]], constant Uniforms &u [[buffer(1)]]) {
        Vertex v = vertices[id];
        float3 p = v.position;
        float4 t = u.turn;
        float y = p.y * t.w - p.z * t.z, z = p.y * t.z + p.z * t.w;
        float3 q = float3(p.x * t.y - y * t.x, p.x * t.x + y * t.y, z);
        float k = 3.86 / (3.86 + q.y);
        float2 pixel = float2(q.x * k * 276 + 315.7, -q.z * k * 272 + 253.8 + 64 * q.y);
        float2 place = (pixel + 60) / float2(738, 627) * 2 - 1;
        Point out;
        out.position = float4(place.x, -place.y, (q.y + 2) / 4, 1);
        // A shut eye is fur of its own color; heat reddens it like the rest.
        float lid = float(v.lid.a) / 255 * u.shut;
        float3 fur = float3(v.lid.rgb);
        out.color = mix(mix(float3(v.cold.rgb), fur, lid), mix(float3(v.hot.rgb), fur * float3(1.31, 0.38, 0.33), lid), u.heat) / 255;
        out.shown = u.frontOnly > 0 ? float(v.cold.a) / 255 : 1;
        // The rim of a model made from a picture is cut along the picture's edge.
        out.cover = float(v.hot.a) / 255;
        return out;
    }

    struct Paint { float4 color [[color(0), index(0)]]; float4 erase [[color(0), index(1)]]; };

    fragment Paint headFragment(Point in [[stage_in]]) {
        float cover = saturate((in.cover - 0.5) / max(fwidth(in.cover), 0.001) + 0.5);
        if (cover < 0.02) discard_fragment();
        // A nearer part that is not shown still erases what lies behind it.
        return { in.shown > 0.5 ? float4(in.color, 1) * cover : float4(0), float4(cover) };
    }
    """
}
