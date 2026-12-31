import MetalKit

/// Draws a room's finished picture around the camera, adding up the layers of the lamps that are on.
@MainActor
final class RoomPictureRenderer: NSObject, MTKViewDelegate {
    var camera: RoomCamera
    private let picture: RoomPicture
    var scene: RoomPicture.Scene { picture.scene }
    private let queue: any MTLCommandQueue
    private let pipeline: any MTLRenderPipelineState
    private var fade: LampFade
    /// The light beyond each doorway.
    private var fadeBeyond: LampFade
    private let doorSides: [SIMD3<Float>]
    /// The view it is moving to.
    private var goal: RoomCamera?
    /// The turn to the main part of the room, and whether someone still faces the way they came in.
    private var turn: RoomTurn?
    private var hasJustArrived = true
    private var lastDraw: CFTimeInterval?
    /// What is going on in the room, and how far it has come into view.
    private var moment: RoomMomentPicture?
    private var fadeMoment = LampFade([.zero])
    /// What the room's screen shows, and the directions that lie on it.
    private var film: FilmScreen?
    private var screenPlaces: [SIMD3<Float>] = []
    /// What the windows show.
    private var weather: RoomWeather?
    private var isFalling: Bool { picture.air != nil && weather?.isMoving == true }

    /// The light of the lamps, in the room and beyond each of its doorways.
    struct Levels {
        let lamps, beyond: [SIMD3<Float>]

        init(_ scene: RoomPicture.Scene, of room: String, in house: House, light: HouseLight) {
            let levels = scene.levels(of: room, in: house, daylight: light.indoors)
            lamps = zip(scene.strengths(for: levels), scene.tints(of: room, in: house, daylight: light.indoors)).map { $0 * $1 }
            beyond = zip(scene.levelsBeyond(in: house), scene.tintsBeyond(in: house)).map { $0 * $1 }
        }
    }

    /// How many layers the shader has room for.
    static let places = 8

    /// Matches `PictureFrame` in RoomPictureShaders.metal.
    private struct Frame {
        var forward, right, up: SIMD4<Float>
        /// The white balance, then the exposure.
        var white: SIMD4<Float>
        /// The light of each layer, for as many as there are `places`.
        var lights: (
            SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>
        )
        var count: Int32
        var doorways: Int32
        /// How many layers have a part that looks different.
        var changed: Int32
        /// How far what is going on has come into view.
        var moment: Float
        /// The left and top of that part, then its width and height, as shares of the picture.
        var box: SIMD4<Float>
        /// See `RoomMoment.Screen.places`. The last numbers are the light of something white on the screen, or 0 without one.
        var screen: (SIMD4<Float>, SIMD4<Float>, SIMD4<Float>)
        /// How strong the light of what is going on is.
        var glow: SIMD4<Float>
        /// See `RoomWeather`. Zero for a room without a window.
        var outside, falling: SIMD4<Float>
    }

    init?(picture: RoomPicture, format: MTLPixelFormat, levels: Levels, yaw: Float, hasControlsBelow: Bool) {
        guard let device = picture.layers.first?.brightness.device, let queue = device.makeCommandQueue(),
              let pipeline = Self.prepared[format] ?? Self.descriptor(for: format, on: device)
                  .flatMap({ try? device.makeRenderPipelineState(descriptor: $0) })
        else { return nil }
        Self.prepared[format] = pipeline
        self.picture = picture
        self.queue = queue
        self.pipeline = pipeline
        fade = LampFade(levels.lamps)
        fadeBeyond = LampFade(levels.beyond)
        doorSides = picture.scene.litDoorways.flatMap(\.sides)
        camera = RoomCamera(yaw: yaw, pitch: picture.scene.pitch, hasControlsBelow: hasControlsBelow)
    }

    /// Made once, because it takes a moment.
    private static var prepared: [MTLPixelFormat: any MTLRenderPipelineState] = [:]

    /// Gets ready before the first room opens. Returns whether this device can draw rooms.
    @discardableResult
    static func prepare(for format: MTLPixelFormat = .bgra8Unorm) async -> Bool {
        if prepared[format] != nil { return true }
        guard let device = MTLCreateSystemDefaultDevice(), let descriptor = descriptor(for: format, on: device) else { return false }
        prepared[format] = try? await device.makeRenderPipelineState(descriptor: descriptor)
        return prepared[format] != nil
    }

    private nonisolated static func descriptor(for format: MTLPixelFormat, on device: any MTLDevice) -> MTLRenderPipelineDescriptor? {
        guard let library = device.makeDefaultLibrary() else { return nil }
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "pictureVertex")
        descriptor.fragmentFunction = library.makeFunction(name: "pictureFragment")
        descriptor.colorAttachments[0].pixelFormat = format
        return descriptor
    }

    /// Fades the lamps to new levels.
    func light(_ levels: Levels, in view: MTKView) {
        let changed = fade.aim(at: levels.lamps), changedBeyond = fadeBeyond.aim(at: levels.beyond)
        if changed || changedBeyond { view.keepDrawing() }
    }

    /// Shows the weather in the windows.
    func show(_ weather: RoomWeather, in view: MTKView) {
        guard picture.air != nil, weather != self.weather else { return }
        self.weather = weather
        if isFalling { view.keepDrawing() } else { view.setNeedsDisplay() }
    }

    /// Shows what is going on, and turns to it. Nil when it is over.
    func show(_ moment: RoomMomentPicture?, film: FilmScreen?, in view: MTKView) {
        if let moment {
            self.moment = moment
            self.film = film
            screenPlaces = moment.moment.screen?.places ?? []
        }
        let changed = fadeMoment.aim(at: [moment == nil ? .zero : .one])
        if changed, let yaw = moment?.moment.yaw, goal == nil {
            hasJustArrived = false
            turn = RoomTurn(from: camera.yaw, to: yaw)
        }
        if changed || film?.isRunning == true { view.keepDrawing() } else { view.setNeedsDisplay() }
    }

    /// Steps up to a doorway, while the room beyond it loads.
    func walk(to door: Doorway, in view: MTKView) {
        stand()
        goal = camera.facing(door)
        view.keepDrawing()
    }

    /// Turns to the main part of the room, once, unless a finger was there first.
    func settle(in view: MTKView) {
        guard hasJustArrived else { return }
        hasJustArrived = false
        turn = RoomTurn(from: camera.yaw, to: scene.yaw)
        view.keepDrawing()
    }

    /// Stops a walk or a turn, because a finger takes over.
    func stand() {
        goal = nil
        turn = nil
        hasJustArrived = false
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        view.setNeedsDisplay()
    }

    func draw(in view: MTKView) {
        let now = CACurrentMediaTime(), seconds = Float(min(0.05, now - (lastDraw ?? now - 0.016)))
        lastDraw = now
        _ = fade.step(seconds)
        _ = fadeBeyond.step(seconds)
        _ = fadeMoment.step(seconds)
        // What is over goes once it is out of sight.
        if fadeMoment.isSettled, fadeMoment.levels == [0] { (moment, film) = (nil, nil) }
        if let goal, camera.approach(goal, seconds) { self.goal = nil }
        if let yaw = turn?.step(seconds) { camera.yaw = yaw }
        if turn?.isDone == true { turn = nil }
        if fade.isSettled, fadeBeyond.isSettled, fadeMoment.isSettled, film?.isRunning != true, !isFalling, goal == nil, turn == nil, !view.isPaused {
            view.drawOnlyWhenAsked()
            lastDraw = nil
        }
        guard let commands = queue.makeCommandBuffer() else { return }
        film?.advance(with: commands)
        guard let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable,
              let encoder = commands.makeRenderCommandEncoder(descriptor: pass)
        else { return commands.commit() }
        var frame = frame(for: SIMD2(view.drawableSize))
        encoder.setRenderPipelineState(pipeline)
        encoder.setVertexBytes(&frame, length: MemoryLayout<Frame>.stride, index: 0)
        encoder.setFragmentBytes(&frame, length: MemoryLayout<Frame>.stride, index: 0)
        // Rooms with fewer lamps repeat a layer, which the shader then skips.
        let layers = (0..<Self.places).map { picture.layers[min($0, picture.layers.count - 1)] } + [picture.next ?? picture.layers[0]]
        encoder.setFragmentTextures(layers.map(\.brightness), range: 0..<layers.count)
        encoder.setFragmentTextures(layers.map(\.color), range: layers.count..<2 * layers.count)
        // The same for what is going on.
        let changed = [moment?.glow ?? picture.layers[0]] + (0..<RoomMomentPicture.places).map { place in
            moment.flatMap { $0.layers.isEmpty ? nil : $0.layers[min(place, $0.layers.count - 1)] } ?? picture.layers[0]
        }
        encoder.setFragmentTextures(changed.map(\.brightness), range: 18..<18 + changed.count)
        encoder.setFragmentTextures(changed.map(\.color), range: 18 + changed.count..<18 + 2 * changed.count)
        encoder.setFragmentTexture(film?.picture ?? picture.layers[0].brightness, index: 18 + 2 * changed.count)
        encoder.setFragmentTexture(picture.air ?? picture.layers[0].brightness, index: 19 + 2 * changed.count)
        // Each doorway takes four places, and the first three of them carry the red, green and blue of its light.
        let brightness = fadeBeyond.levels
        let held = zip(picture.scene.strengthsBeyond(for: brightness, in: fade.levels), brightness).map { $1 > 0 ? $0 / $1 : 0 }
        let beyond = zip(fadeBeyond.lights, held).map { $0 * $1 }
        var sides = doorSides.enumerated().map { place, side -> SIMD4<Float> in
            let door = place / 4, part = place % 4
            return SIMD4(side, part < 3 && door < beyond.count ? beyond[door][part] : 0)
        }
        if sides.isEmpty { sides = [.zero] }
        encoder.setFragmentBytes(sides, length: sides.count * MemoryLayout<SIMD4<Float>>.stride, index: 1)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        commands.present(drawable)
        commands.commit()
    }

    private func frame(for size: SIMD2<Float>) -> Frame {
        let reach = camera.reach(in: size), levels = fade.levels, scene = picture.scene
        let up = camera.up * reach.y, forward = camera.forward - up * camera.lift(in: size)
        // A screen lights nothing until it has a picture.
        let isDark = moment?.moment.screen != nil && film?.picture == nil
        let amount = isDark ? 0 : fadeMoment.levels[0], glow = glow, added = (moment?.moment.mean ?? 0) * amount * glow.max()
        let light = { [lights = fade.lights] (at: Int) in at < lights.count ? SIMD4(lights[at], 0) : .zero }
        return Frame(
            forward: SIMD4(forward, 0), right: SIMD4(camera.right * reach.x, 0), up: SIMD4(up, 0),
            white: SIMD4(scene.whiteBalance(for: levels, with: added), scene.exposure(for: levels, with: added)),
            lights: (light(0), light(1), light(2), light(3), light(4), light(5), light(6), light(7)),
            count: Int32(levels.count), doorways: Int32(doorSides.count / 4),
            changed: Int32(moment?.layers.count ?? 0), moment: amount, box: box, screen: screen, glow: SIMD4(glow, 0),
            outside: weather?.outside ?? .zero, falling: weather?.falling(at: CACurrentMediaTime(), under: scene.air?.sky ?? 0) ?? .zero
        )
    }

    private var box: SIMD4<Float> {
        guard let moment, !moment.layers.isEmpty, let box = moment.moment.box else { return .zero }
        return SIMD4(box.map { Float($0) }) / Float(scene.width) * [1, 2, 1, 2]
    }

    private var screen: (SIMD4<Float>, SIMD4<Float>, SIMD4<Float>) {
        guard screenPlaces.count == 3, film?.picture != nil, let screen = moment?.moment.screen else { return (.zero, .zero, .zero) }
        let white = screen.white(in: fade.lights)
        return (SIMD4(screenPlaces[0], white.x), SIMD4(screenPlaces[1], white.y), SIMD4(screenPlaces[2], white.z))
    }

    /// A brighter screen lights the room more.
    private var glow: SIMD3<Float> {
        guard let moment, moment.glow != nil else { return .zero }
        guard let screen = moment.moment.screen, screen.light > 0 else { return .one }
        return screen.white(in: fade.lights) / screen.light
    }
}
