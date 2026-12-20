import CoreText
import Foundation

enum FontRegistrar {
    static func registerBundledFonts() {
        let fileManager = FileManager.default
        guard let enumerator = fileManager.enumerator(
            at: Bundle.main.bundleURL,
            includingPropertiesForKeys: nil
        ) else {
            return
        }

        for case let url as URL in enumerator where url.pathExtension.lowercased() == "ttf" {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}
