import Metal

/// Makes the prints, away from the main thread. A print looks the same as `LitFloor`.
actor FloorPrinter {
    private let kit: FloorStageKit
    /// They stay the same in any light.
    private var heights: [URL: FloorPrint.Heights] = [:]
    private static let whole = CGRect(x: 0, y: 0, width: 1, height: 1)

    init(kit: FloorStageKit) { self.kit = kit }

    /// - Parameter load: gets the pictures that this needs from disk.
    func print(_ look: FloorLook, load: @Sendable ([URL]) async -> [URL: FloorImage]) async -> FloorPrint? {
        let file = look.scene.heights, known = file.flatMap { heights[$0] }
        let images = await load(look.pictures + (known == nil ? [file].compactMap(\.self) : []))
        guard !Task.isCancelled else { return nil }
        if let file, known == nil { heights[file] = images[file].flatMap(measure) }
        return autoreleasepool { print(look, from: images, heights: file.flatMap { heights[$0] }) }
    }

    private func print(_ look: FloorLook, from images: [URL: FloorImage], heights: FloorPrint.Heights?) -> FloorPrint? {
        guard let commands = kit.queue.makeCommandBuffer(), let blit = commands.makeBlitCommandEncoder(),
              let picture = texture(.bgra8Unorm, look.width, look.height)
        else { return nil }
        var parts: [URL: any MTLTexture] = [:]
        for (url, image) in images where url != look.scene.heights { parts[url] = copy(of: image, with: blit) }
        blit.endEncoding()
        guard parts[look.scene.base] != nil, draw(look, from: parts, on: picture, with: commands),
              let brightness = part(of: picture, .r8Unorm, kit.brightness, with: commands),
              let color = part(of: picture, .rg8Unorm, kit.color, shrunk: 2, with: commands),
              let solidity = part(of: picture, .r8Unorm, kit.solidity, shrunk: look.endsSoftly ? 2 : 1, with: commands)
        else { return nil }
        commands.commit()
        commands.waitUntilCompleted()
        guard commands.status == .completed else { return nil }
        return FloorPrint(look: look, parts: (brightness, color, solidity), heights: heights)
    }

    private func measure(_ image: FloorImage) -> FloorPrint.Heights? {
        guard let commands = kit.queue.makeCommandBuffer(), let blit = commands.makeBlitCommandEncoder() else { return nil }
        let picture = copy(of: image, with: blit)
        blit.endEncoding()
        guard let picture, let tops = part(of: picture, .rg8Unorm, kit.tops, with: commands),
              let reach = part(of: picture, .r8Unorm, kit.reach, with: commands)
        else { return nil }
        commands.commit()
        commands.waitUntilCompleted()
        return commands.status == .completed ? FloorPrint.Heights(tops: tops, reach: reach) : nil
    }

    private func draw(
        _ look: FloorLook, from parts: [URL: any MTLTexture], on picture: any MTLTexture, with commands: any MTLCommandBuffer
    ) -> Bool {
        let scene = look.scene, darkness = look.light.darkness, car = look.hasCar ? scene.car : nil
        guard let encoder = encoder(onto: picture, with: commands) else { return false }
        func stamp(_ url: URL, _ frame: CGRect, _ pipeline: any MTLRenderPipelineState, light: SIMD4<Float> = .one) {
            guard let part = parts[url], light.w > 0 else { return }
            var light = light
            encoder.setFragmentBytes(&light, length: MemoryLayout<SIMD4<Float>>.stride, index: 0)
            encoder.setFragmentTexture(part, index: 0)
            fill(frame, pipeline, with: encoder)
        }
        stamp(scene.base, Self.whole, kit.covers)
        if let car { stamp(scene.url(of: car.file), car.frame, kit.covers) }
        let shade = Float(Nightfall.shade * darkness)
        var night = SIMD4(SIMD3<Float>(Nightfall.color) * shade, shade)
        encoder.setFragmentBytes(&night, length: MemoryLayout<SIMD4<Float>>.stride, index: 0)
        fill(Self.whole, kit.darkens, with: encoder)
        if let car, look.isCharging { stamp(scene.url(of: car.charging.file), car.charging.frame, kit.adds) }
        for glow in scene.spaces.flatMap({ $0.glows ?? [] }) {
            guard let light = look.glows[glow.file] else { continue }
            let level = Float(light.level * Nightfall.lampShare(in: darkness))
            stamp(scene.url(of: glow.file), glow.frame, kit.adds, light: SIMD4(SIMD3<Float>(light.color), 1) * level)
        }
        // Added light makes its whole rectangle solid.
        stamp(scene.base, Self.whole, kit.cuts)
        encoder.endEncoding()
        return true
    }

    /// A texture with a part of what each dot of a picture holds.
    private func part(
        of picture: any MTLTexture, _ format: MTLPixelFormat, _ pipeline: any MTLRenderPipelineState, shrunk: Int = 1,
        with commands: any MTLCommandBuffer
    ) -> (any MTLTexture)? {
        guard let part = texture(format, (picture.width + shrunk - 1) / shrunk, (picture.height + shrunk - 1) / shrunk),
              let encoder = encoder(onto: part, with: commands)
        else { return nil }
        encoder.setFragmentTexture(picture, index: 0)
        fill(Self.whole, pipeline, with: encoder)
        encoder.endEncoding()
        return part
    }

    private func encoder(onto texture: any MTLTexture, with commands: any MTLCommandBuffer) -> (any MTLRenderCommandEncoder)? {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .clear
        // Without this it starts out solid black.
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        pass.colorAttachments[0].storeAction = .store
        return commands.makeRenderCommandEncoder(descriptor: pass)
    }

    private func fill(_ frame: CGRect, _ pipeline: any MTLRenderPipelineState, with encoder: any MTLRenderCommandEncoder) {
        var place = SheetPlace(frame)
        encoder.setRenderPipelineState(pipeline)
        encoder.setVertexBytes(&place, length: MemoryLayout<SheetPlace>.stride, index: 0)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
    }

    private func texture(
        _ format: MTLPixelFormat, _ width: Int, _ height: Int, usage: MTLTextureUsage = [.renderTarget, .shaderRead]
    ) -> (any MTLTexture)? {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: width, height: height, mipmapped: false)
        descriptor.storageMode = .private
        descriptor.usage = usage
        return kit.queue.device.makeTexture(descriptor: descriptor)
    }

    private func copy(of image: FloorImage, with blit: any MTLBlitCommandEncoder) -> (any MTLTexture)? {
        guard let texture = texture(.bgra8Unorm, image.width, image.height, usage: .shaderRead) else { return nil }
        blit.copy(
            from: image.dots, sourceOffset: 0, sourceBytesPerRow: image.bytesPerRow, sourceBytesPerImage: image.dots.length,
            sourceSize: MTLSize(width: image.width, height: image.height, depth: 1),
            to: texture, destinationSlice: 0, destinationLevel: 0, destinationOrigin: MTLOrigin()
        )
        return texture
    }
}
