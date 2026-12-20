import SwiftUI
import UIKit

enum BundleImage {
    static func uiImage(named name: String) -> UIImage? {
        if let image = UIImage(named: name) {
            return image
        }

        let subdirectories = [
            "Resources/Images",
            "Images",
            "Resources",
        ]

        for subdirectory in subdirectories {
            if let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: subdirectory),
               let image = UIImage(contentsOfFile: url.path) {
                return image
            }
        }

        if let url = Bundle.main.url(forResource: name, withExtension: "png"),
           let image = UIImage(contentsOfFile: url.path) {
            return image
        }

        return nil
    }

    static func image(named name: String) -> Image {
        if let uiImage = uiImage(named: name) {
            return Image(uiImage: uiImage)
        }
        return Image(systemName: "photo")
    }
}
