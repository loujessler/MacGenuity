//
//  MenuBarLabel.swift
//  MacGenuity
//
//  Tray icon. Always renders something — even when no device is connected
//  or permission is missing — so the user can always reach the menu.
//

import AppKit
import SwiftUI

struct MenuBarLabel: View {
    @ObservedObject var viewModel: DeviceViewModel
    @ObservedObject var settings: AppSettings

    var body: some View {
        if viewModel.status == .permissionRequired {
            Image(systemName: "lock.shield")
        } else if let battery = viewModel.battery, viewModel.status != .disconnected {
            let label = "Battery \(battery.percent)%" + (battery.isCharging ? ", charging" : "")
            Image(nsImage: Self.batteryImage(percent: battery.percent, showPercent: settings.showBatteryPercent))
                .accessibilityLabel(label)
                .help(label)
        } else {
            HyperXMark()
        }
    }

    private static func batteryImage(percent: Int, showPercent: Bool) -> NSImage {
        // MenuBarExtra renders a template image and applies the system tint.
        let image = NSImage(size: NSSize(width: 20, height: 20), flipped: false) { rect in
            let ringRect = rect.insetBy(dx: 1.25, dy: 1.25)
            let ring = NSBezierPath(ovalIn: ringRect)
            ring.lineWidth = 1.5
            NSColor.black.withAlphaComponent(0.28).setStroke()
            ring.stroke()

            NSColor.black.setStroke()
            if percent == 100 {
                ring.stroke()
            } else if percent > 0 {
                let progress = NSBezierPath()
                progress.appendArc(withCenter: NSPoint(x: rect.midX, y: rect.midY), radius: ringRect.width / 2,
                                   startAngle: 90, endAngle: 90 - CGFloat(percent) * 3.6, clockwise: true)
                progress.lineWidth = ring.lineWidth
                progress.lineCapStyle = .round
                progress.stroke()
            }

            if showPercent {
                let text = NSAttributedString(string: String(percent), attributes: [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: percent == 100 ? 8 : 10, weight: .semibold),
                    .foregroundColor: NSColor.black
                ])
                let size = text.size()
                text.draw(at: NSPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2))
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
