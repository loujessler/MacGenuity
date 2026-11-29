import AppKit

enum BrandMark {
    static let menuBarSize = NSSize(width: 20, height: 20)

    static func draw(in rect: NSRect, monochrome: Bool) {
        let scale = min(rect.width / 100, rect.height / 72)
        let origin = NSPoint(x: rect.midX - 51 * scale, y: rect.midY - 35 * scale)

        func path(_ points: [(CGFloat, CGFloat)]) -> NSBezierPath {
            let shape = NSBezierPath()
            for (index, point) in points.enumerated() {
                let mapped = NSPoint(x: origin.x + point.0 * scale, y: origin.y + point.1 * scale)
                if index == 0 { shape.move(to: mapped) } else { shape.line(to: mapped) }
            }
            shape.close()
            return shape
        }

        let left = path([(4, 8), (22, 8), (27, 43), (45, 21), (56, 34), (29, 66), (13, 66)])
        let right = path([(45, 16), (55, 5), (78, 34), (74, 8), (92, 8), (100, 66), (84, 66)])

        if monochrome {
            NSColor.black.setFill()
            left.fill()
            right.fill()
        } else {
            NSGradient(starting: NSColor(srgbRed: 0.65, green: 0.06, blue: 0.15, alpha: 1),
                       ending: NSColor(srgbRed: 1, green: 0.34, blue: 0.37, alpha: 1))?.draw(in: left, angle: 78)
            NSGradient(colors: [
                NSColor(srgbRed: 0.55, green: 0.57, blue: 0.63, alpha: 1),
                NSColor(srgbRed: 0.91, green: 0.92, blue: 0.95, alpha: 1),
                NSColor(srgbRed: 0.67, green: 0.7, blue: 0.76, alpha: 1),
                .white
            ], atLocations: [0, 0.48, 0.50, 1], colorSpace: .sRGB)?.draw(in: right, angle: 85)
        }
    }
}
