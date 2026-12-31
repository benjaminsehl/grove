import Metal

/// The light of one lamp in every direction, on scales that keep dim areas as fine as bright ones.
struct LightPicture {
    let brightness: any MTLTexture
    /// Red and blue, each against the brightness. An eye sees colors less sharply, so this one is smaller.
    let color: any MTLTexture

    /// The main light has the finest steps. The other lamps take a quarter of the memory, with a fine grain that hides
    /// their larger steps.
    init(width: Int, height: Int, isMain: Bool, device: any MTLDevice) throws {
        brightness = try device.makePicture(isMain ? .r16Unorm : .r8Unorm, width: width, height: height)
        let share = isMain ? 2 : 4
        color = try device.makePicture(isMain ? .rg16Unorm : .rg8Unorm, width: width / share, height: height / share)
    }
}

private extension MTLDevice {
    func makePicture(_ format: MTLPixelFormat, width: Int, height: Int) throws -> any MTLTexture {
        let shape = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: width, height: height, mipmapped: false)
        shape.usage = [.shaderRead, .shaderWrite]
        shape.storageMode = .private
        guard let texture = makeTexture(descriptor: shape) else { throw RoomPicture.LoadError.unreadable }
        return texture
    }
}
