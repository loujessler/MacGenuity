import AppKit
import SwiftUI

struct MacGenuityMark: View {
    var body: some View {
        Image(nsImage: Self.image)
            .accessibilityLabel("MacGenuity")
    }

    // A template image lets the system tint the mark with the other status items.
    private static let image: NSImage = {
        let drawing = ["pdf", "png"].lazy.compactMap { ext in
            Bundle.main.url(forResource: "MenuBarIcon", withExtension: ext).flatMap(NSImage.init(contentsOf:))
        }.first { $0.size.width > 0 && $0.size.height > 0 }

        let image = NSImage(size: BrandMark.menuBarSize, flipped: false) { rect in
            if let drawing {
                let scale = min(rect.width / drawing.size.width, rect.height / drawing.size.height)
                let width = drawing.size.width * scale
                let height = drawing.size.height * scale
                drawing.draw(in: NSRect(x: rect.midX - width / 2, y: rect.midY - height / 2,
                                        width: width, height: height))
            } else {
                BrandMark.draw(in: rect.insetBy(dx: 1, dy: 3), monochrome: true)
            }
            return true
        }
        image.isTemplate = true
        return image
    }()
}
