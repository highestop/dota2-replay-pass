import AppKit
import CoreText
import Foundation
import ReplayPassCore

@MainActor
final class AssetLoader {
    static let shared = AssetLoader()

    let catalog: ReplayCatalog
    private let resourcesRoot: URL?
    private let imageCache = NSCache<NSString, NSImage>()

    private init() {
        self.resourcesRoot = Self.locateResourcesRoot()
        if let catalogURL = self.resourcesRoot?.appendingPathComponent("catalog.json") {
            self.catalog = ReplayCatalog.load(from: catalogURL)
        } else {
            self.catalog = .empty
        }
        imageCache.countLimit = 400
        if let fontURL = resourcesRoot?.appendingPathComponent("Fonts/SmileySans-Oblique.otf") {
            CTFontManagerRegisterFontsForURL(fontURL as CFURL, .process, nil)
        }
    }

    private static func locateResourcesRoot() -> URL? {
        // 1. Inside packaged .app bundle: Contents/Resources/Resources or Contents/Resources
        if let resURL = Bundle.main.resourceURL {
            let nested = resURL.appendingPathComponent("Resources", isDirectory: true)
            if FileManager.default.fileExists(atPath: nested.appendingPathComponent("catalog.json").path) {
                return nested
            }
            if FileManager.default.fileExists(atPath: resURL.appendingPathComponent("catalog.json").path) {
                return resURL
            }
            // SwiftPM resource bundle embedded inside Contents/Resources
            if let spmBundleURL = resURL.appendingPathComponent("Dota2ReplayPass_Dota2ReplayPass.bundle") as URL?,
               let spmBundle = Bundle(url: spmBundleURL),
               let spmRes = spmBundle.resourceURL {
                let spmNested = spmRes.appendingPathComponent("Resources", isDirectory: true)
                if FileManager.default.fileExists(atPath: spmNested.appendingPathComponent("catalog.json").path) {
                    return spmNested
                }
            }
        }
        // 2. SwiftPM direct execution (.build/...)
        #if SWIFT_PACKAGE
        if let url = Bundle.module.resourceURL?.appendingPathComponent("Resources", isDirectory: true),
           FileManager.default.fileExists(atPath: url.appendingPathComponent("catalog.json").path) {
            return url
        }
        #endif
        return nil
    }

    func heroMeta(for heroID: Int) -> HeroMeta? {
        catalog.hero(for: heroID)
    }

    func itemMeta(for itemID: Int) -> ItemMeta? {
        catalog.item(for: itemID)
    }

    func heroVerticalImage(heroID: Int) -> NSImage? {
        guard let slug = catalog.hero(for: heroID)?.slug else { return nil }
        let key = "hero:\(slug)" as NSString
        if let cached = imageCache.object(forKey: key) { return cached }
        guard let url = resourcesRoot?.appendingPathComponent("HeroesVert/\(slug).jpg"),
              let img = NSImage(contentsOf: url) else {
            return nil
        }
        imageCache.setObject(img, forKey: key)
        return img
    }

    /// Sized up front so the SVG is drawn as vectors at the display scale.
    func icon(_ name: String, size: CGFloat) -> NSImage? {
        let key = "icon:\(name):\(size)" as NSString
        if let cached = imageCache.object(forKey: key) { return cached }
        guard let url = resourcesRoot?.appendingPathComponent("Icons/\(name).svg"),
              let image = NSImage(contentsOf: url) else { return nil }
        image.size = NSSize(width: size, height: size)
        image.isTemplate = true
        imageCache.setObject(image, forKey: key)
        return image
    }

    /// Full-body render with transparency, used by the poster. Not cached: only one is shown at a time.
    func heroRenderImage(heroID: Int) -> NSImage? {
        guard let slug = catalog.hero(for: heroID)?.slug,
              let url = resourcesRoot?.appendingPathComponent("HeroRenders/\(slug).heic") else { return nil }
        return NSImage(contentsOf: url)
    }

    func itemImage(itemID: Int) -> NSImage? {
        guard itemID > 0, let slug = catalog.item(for: itemID)?.slug else { return nil }
        let key = "item:\(slug)" as NSString
        if let cached = imageCache.object(forKey: key) { return cached }
        guard let url = resourcesRoot?.appendingPathComponent("Items/\(slug).jpg"),
              let img = NSImage(contentsOf: url) else {
            return nil
        }
        imageCache.setObject(img, forKey: key)
        return img
    }
}
