import UIKit
import ImageIO

/// Pictures live as separate files next to planner.json.
enum ImageStore {
    static var folder = URL.documentsDirectory.appending(path: "Images")
    private static let cache = NSCache<NSString, UIImage>()

    static func url(_ id: String) -> URL { folder.appending(path: id) }

    static func save(_ image: UIImage) -> String? {
        let longest = max(image.size.width, image.size.height) * image.scale
        var out = image
        if longest > 2600 {
            let k = 2600 / longest
            let size = CGSize(width: image.size.width * image.scale * k, height: image.size.height * image.scale * k)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            out = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        }
        guard let data = out.jpegData(compressionQuality: 0.9) else { return nil }
        let id = UUID().uuidString + ".jpg"
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: url(id), options: .atomic)
            return id
        } catch { return nil }
    }

    static func full(_ id: String) -> UIImage? { UIImage(contentsOfFile: url(id).path) }

    static func thumb(_ id: String) -> UIImage? {
        if let hit = cache.object(forKey: id as NSString) { return hit }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceThumbnailMaxPixelSize: 1000]
        guard let source = CGImageSourceCreateWithURL(url(id) as CFURL, nil),
              let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let image = UIImage(cgImage: cg)
        cache.setObject(image, forKey: id as NSString)
        return image
    }

    static func removeAll(except keep: Set<String>) {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        for file in files where !keep.contains(file) { try? FileManager.default.removeItem(at: url(file)) }
    }
}
