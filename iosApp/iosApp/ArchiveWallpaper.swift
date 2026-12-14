import SwiftUI
import PhotosUI
import ImageIO

private enum WallpaperFile {
    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 1
        return cache
    }()
    static var folder: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    static func resolve(_ path: String) -> URL {
        let url = URL(fileURLWithPath: path)
        if url.lastPathComponent.hasPrefix("archivemesh-wall-") {
            return folder.appendingPathComponent(url.lastPathComponent)
        }
        return url
    }

    static func removeOwned(_ path: String?) {
        guard let path, URL(fileURLWithPath: path).lastPathComponent.hasPrefix("archivemesh-wall-") else { return }
        cache.removeObject(forKey: resolve(path).path as NSString)
        try? FileManager.default.removeItem(at: resolve(path))
    }

    static func thumbnail(_ url: URL) -> UIImage? {
        let owned = url.lastPathComponent.hasPrefix("archivemesh-wall-")
        if owned, let cached = cache.object(forKey: url.path as NSString) { return cached }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 3000,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let result = UIImage(cgImage: image)
        if owned { cache.setObject(result, forKey: url.path as NSString) }
        return result
    }
}

struct ArchiveWallpaper: View {
    let path: String?
    let dim: Double
    let blur: Double
    @State private var image: UIImage?

    var body: some View {
        Color.black.overlay {
            if let image {
                GeometryReader { proxy in
                    Image(uiImage: image).resizable().scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .blur(radius: max(0, blur), opaque: true)
                        .overlay(Color.black.opacity(min(0.95, max(0, dim))))
                        .clipped()
                }
            }
        }
        .accessibilityHidden(true)
        .task(id: path) {
            guard let path else { image = nil; return }
            let loaded = await Task.detached(priority: .userInitiated) {
                WallpaperFile.thumbnail(WallpaperFile.resolve(path))
            }.value
            if !Task.isCancelled { image = loaded }
        }
    }
}

extension Diary {
    func removeWallpaper() {
        let old = bridge.photoPath
        bridge.setPhoto(path: nil)
        WallpaperFile.removeOwned(old)
    }
}

struct WallpaperPicker: UIViewControllerRepresentable {
    let diary: Diary

    func makeCoordinator() -> Coordinator { Coordinator(diary: diary) }
    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration()
        config.filter = .images
        config.selectionLimit = 1
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ controller: PHPickerViewController, context: Context) {}

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let diary: Diary
        init(diary: Diary) { self.diary = diary }
        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            diary.wallpaperPicker = false
            guard let provider = results.first?.itemProvider else { return }
            provider.loadFileRepresentation(forTypeIdentifier: "public.image") { [diary] url, _ in
                do {
                    guard let url, let photo = WallpaperFile.thumbnail(url),
                          let bytes = photo.jpegData(compressionQuality: 0.9) else {
                        throw CocoaError(.fileReadCorruptFile)
                    }
                    let file = WallpaperFile.folder.appendingPathComponent("archivemesh-wall-\(UUID().uuidString).jpg")
                    try bytes.write(to: file, options: [.atomic, .completeFileProtection])
                    DispatchQueue.main.async {
                        let old = diary.bridge.photoPath
                        diary.bridge.setPhoto(path: file.path)
                        WallpaperFile.removeOwned(old)
                    }
                } catch {
                    DispatchQueue.main.async { diary.errorMessage = "Проверь доступ к фото и свободное место." }
                }
            }
        }
    }
}
