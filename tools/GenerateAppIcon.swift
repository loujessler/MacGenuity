import AppKit

@main
struct GenerateAppIcon {
    static func main() throws {
        let arguments = CommandLine.arguments
        let output = URL(fileURLWithPath: arguments.dropFirst().first ?? "AppIcon.icns")
        if output.pathExtension == "png" {
            try appIcon(pixels: 1024).write(to: output)
        } else {
            try writeIconset(to: output)
        }
        if arguments.count > 2 {
            try writeMenuBarPDF(to: URL(fileURLWithPath: arguments[2]))
        }
    }

    private static func appIcon(pixels: Int) throws -> Data {
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                                             bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                             isPlanar: false, colorSpaceName: .deviceRGB,
                                             bytesPerRow: 0, bitsPerPixel: 0),
              let context = NSGraphicsContext(bitmapImageRep: bitmap) else { throw DrawingError.render }
        let rect = NSRect(x: 0, y: 0, width: pixels, height: pixels)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.cgContext.clear(rect)
        drawTile(in: rect)
        NSGraphicsContext.restoreGraphicsState()
        guard let png = bitmap.representation(using: .png, properties: [:]) else { throw DrawingError.render }
        return png
    }

    private static func drawTile(in rect: NSRect) {
        let unit = rect.width / 1024
        let tile = rect.insetBy(dx: 66 * unit, dy: 66 * unit)
        let outline = NSBezierPath(roundedRect: tile, xRadius: 201 * unit, yRadius: 201 * unit)
        NSGradient(starting: NSColor(srgbRed: 0.08, green: 0.08, blue: 0.11, alpha: 1),
                   ending: NSColor(srgbRed: 0.22, green: 0.23, blue: 0.27, alpha: 1))?.draw(in: outline, angle: 124)

        NSGraphicsContext.saveGraphicsState()
        outline.addClip()
        NSGradient(starting: NSColor(srgbRed: 0.62, green: 0.08, blue: 0.16, alpha: 0.28),
                   ending: .clear)?.draw(fromCenter: NSPoint(x: 310 * unit, y: 364 * unit),
                                         radius: 0, toCenter: NSPoint(x: 310 * unit, y: 364 * unit),
                                         radius: 475 * unit, options: [])
        NSGraphicsContext.restoreGraphicsState()

        NSGradient(starting: .white.withAlphaComponent(0.08), ending: .white.withAlphaComponent(0.36))?
            .draw(in: border(in: tile, width: 8 * unit, radius: 201 * unit), angle: 90)
        BrandMark.draw(in: rect.insetBy(dx: 195 * unit, dy: 248 * unit), monochrome: false)
    }

    private static func border(in rect: NSRect, width: CGFloat, radius: CGFloat) -> NSBezierPath {
        let border = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
        border.append(NSBezierPath(roundedRect: rect.insetBy(dx: width, dy: width),
                                   xRadius: radius - width, yRadius: radius - width))
        border.windingRule = .evenOdd
        return border
    }

    private static func writeMenuBarPDF(to output: URL) throws {
        var bounds = NSRect(origin: .zero, size: BrandMark.menuBarSize)
        guard let context = CGContext(output as CFURL, mediaBox: &bounds, nil) else { throw DrawingError.render }
        context.beginPDFPage(nil)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        BrandMark.draw(in: bounds.insetBy(dx: 1, dy: 3), monochrome: true)
        NSGraphicsContext.restoreGraphicsState()
        context.endPDFPage()
        context.closePDF()
    }

    private static func writeIconset(to output: URL) throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(UUID().uuidString).iconset", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }

        for size in [16, 32, 128, 256, 512] {
            try appIcon(pixels: size).write(to: directory.appendingPathComponent("icon_\(size)x\(size).png"))
            try appIcon(pixels: size * 2).write(to: directory.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
        }

        let iconutil = Process()
        iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
        iconutil.arguments = ["-c", "icns", directory.path, "-o", output.path]
        try iconutil.run()
        iconutil.waitUntilExit()
        guard iconutil.terminationStatus == 0 else { throw DrawingError.iconutil }
    }

    private enum DrawingError: Error {
        case render, iconutil
    }
}
