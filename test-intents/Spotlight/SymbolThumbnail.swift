import UIKit

/// Renders an SF Symbol into PNG data so Spotlight results get a thumbnail
/// without shipping real product photography in the POC.
enum SymbolThumbnail {
    private static var cache: [String: Data] = [:]

    static func pngData(systemName: String, size: CGFloat = 120) -> Data? {
        if let cached = cache[systemName] { return cached }

        let configuration = UIImage.SymbolConfiguration(pointSize: size * 0.55, weight: .regular)
        guard let symbol = UIImage(systemName: systemName, withConfiguration: configuration)?
            .withTintColor(.systemPurple, renderingMode: .alwaysOriginal) else { return nil }

        let canvas = CGSize(width: size, height: size)
        let renderer = UIGraphicsImageRenderer(size: canvas)
        let image = renderer.image { context in
            UIColor.secondarySystemBackground.setFill()
            context.fill(CGRect(origin: .zero, size: canvas))
            let target = CGRect(
                x: (canvas.width - symbol.size.width) / 2,
                y: (canvas.height - symbol.size.height) / 2,
                width: symbol.size.width,
                height: symbol.size.height
            )
            symbol.draw(in: target)
        }

        let data = image.pngData()
        cache[systemName] = data
        return data
    }
}
