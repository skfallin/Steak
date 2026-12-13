import Foundation
import ImageIO
import UIKit

/// Dish photo files in Application Support/DishPhotos, referenced by file name only
/// (the container path changes between installs).
enum DishPhotoStore {
    static let longSide: CGFloat = 1568
    private static let maxBytes = 300_000

    private static var folder: URL {
        URL.applicationSupportDirectory.appending(path: "DishPhotos", directoryHint: .isDirectory)
    }

    /// Long side 1568 px (never upscaled), JPEG quality 0.8 down to 0.4 until the file fits in 300 KB.
    static func prepareJPEG(from image: UIImage) -> Data? {
        let scale = min(1, longSide / max(image.size.width, image.size.height))
        let size = CGSize(width: (image.size.width * scale).rounded(), height: (image.size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1 // pixels, not points
        let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        var data: Data?
        for quality in stride(from: 0.8, through: 0.4, by: -0.1) {
            data = resized.jpegData(compressionQuality: quality)
            if let data, data.count <= maxBytes { break }
        }
        return data
    }

    /// Decodes straight to at most `maxPixelSize` on the long side (EXIF orientation applied),
    /// never holding the full-size bitmap: a 48 MP photo would be about 190 MB decoded.
    static func downsample(_ data: Data, maxPixelSize: CGFloat = longSide) -> UIImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }

    /// EXIF DateTimeOriginal + OffsetTimeOriginal of the original picture data.
    static func shootingDate(of data: Data) -> Date? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any],
              let original = exif[kCGImagePropertyExifDateTimeOriginal] as? String
        else { return nil }
        return PhotoDate.parse(exifDateTimeOriginal: original, offset: exif[kCGImagePropertyExifOffsetTimeOriginal] as? String)
    }

    /// Writes `<id>.jpg` and returns its file name.
    /// Readable after the first unlock: the engine runs when the app is woken with the screen locked.
    static func save(_ jpeg: Data, id: UUID) throws -> String {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let filename = "\(id.uuidString).jpg"
        try jpeg.write(to: url(for: filename), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        return filename
    }

    static func url(for filename: String) -> URL {
        folder.appending(path: filename, directoryHint: .notDirectory)
    }

    static func delete(_ filename: String) {
        try? FileManager.default.removeItem(at: url(for: filename))
    }

    /// Removes every photo not in `keeping`.
    static func removeOrphans(keeping: Set<String>) {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        for name in files where !keeping.contains(name) { delete(name) }
    }

    /// Removes the whole folder (wipe / reset).
    static func deleteAll() {
        try? FileManager.default.removeItem(at: folder)
    }
}
