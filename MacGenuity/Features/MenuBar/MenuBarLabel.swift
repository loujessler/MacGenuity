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
                .accessibilityLabel("MacGenuity requires Input Monitoring")
        } else if let battery = viewModel.menuBarBattery, viewModel.status != .disconnected {
            let label = viewModel.sleepingBattery == nil ? battery.accessibilityLabel
                : String(localized: "Mouse asleep · last battery reading: \(battery.percent)%")
            Image(nsImage: Self.batteryImage(battery, showPercent: settings.showBatteryPercent))
                .accessibilityLabel(label)
                .help(label)
        } else {
            MacGenuityMark()
        }
    }

    private static func batteryImage(_ battery: BatteryState, showPercent: Bool) -> NSImage {
        let percent = battery.percent
        // MenuBarExtra renders a template image and applies the system tint.
        let image = NSImage(size: BrandMark.menuBarSize, flipped: false) { rect in
            let ringRect = rect.insetBy(dx: 1.4, dy: 1.4)
            let ring = NSBezierPath(ovalIn: ringRect)
            ring.lineWidth = 1.6
            NSColor.black.withAlphaComponent(0.34).setStroke()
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

            if battery.isCharging, let bolt = NSImage(systemSymbolName: "bolt.fill", accessibilityDescription: nil) {
                let badge = NSRect(x: rect.maxX - 6.5, y: rect.maxY - 7.5, width: 6, height: 7)
                badge.insetBy(dx: -0.6, dy: -0.6).fill(using: .clear)
                bolt.draw(in: badge)
            }

            if showPercent {
                let text = NSAttributedString(string: String(percent), attributes: [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: percent == 100 ? 8.3 : 10.3, weight: .semibold),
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
