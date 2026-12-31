import UIKit

/// Loads the pictures of a floor away from the main thread. They are large, so they are only kept for as long as something
/// shows them.
@MainActor
enum FloorPhotos {
    private static let shown = NSMapTable<NSURL, Photo>.strongToWeakObjects()
    private static let mixer = FloorMixer()

    /// Keeps a picture in memory, for everyone who asks for it.
    final class Photo: Sendable {
        let image: FloorImage
        /// The light it was mixed for. Nil for a picture that always looks the same.
        let light: HouseLight.Mix?

        fileprivate init(image: FloorImage, light: HouseLight.Mix?) {
            self.image = image
            self.light = light
        }
    }

    /// The pictures of a floor, for as long as these are kept.
    static func photos(of scene: FloorScene, in light: HouseLight) async -> [URL: Photo] {
        await photos(scene.pictures, of: scene, in: light)
    }

    /// Some of a floor's pictures, to use once.
    static func images(_ pictures: [URL], of scene: FloorScene, in light: HouseLight) async -> [URL: FloorImage] {
        await photos(pictures, of: scene, in: light).mapValues(\.image)
    }

    private static func photos(_ pictures: [URL], of scene: FloorScene, in light: HouseLight) async -> [URL: Photo] {
        var photos: [URL: Photo] = [:]
        await withTaskGroup(of: (URL, Photo?).self) { group in
            for url in pictures {
                let layers = scene.layers(of: url, isWhite: light.mix.isWhite)
                group.addTask { (url, await photo(at: url, layers, in: scene.folder, light.mix)) }
            }
            for await (url, photo) in group { photos[url] = photo }
        }
        return photos
    }

    private static func photo(at url: URL, _ layers: FloorScene.Sunlit?, in folder: URL, _ light: HouseLight.Mix) async -> Photo? {
        let light = layers == nil ? nil : light
        if let photo = shown.object(forKey: url as NSURL), photo.light == light { return photo }
        let image = if let layers, let light {
            await mixer.mix(layers, in: folder, light: light)
        } else {
            await mixer.photo(at: url)
        }
        guard let image else { return nil }
        let photo = Photo(image: image, light: light)
        shown.setObject(photo, forKey: url as NSURL)
        return photo
    }
}
