import AppKit
import SwiftUI

enum DeviceTheme {
    static let background = adaptive(light: 0xF1F1F4, dark: 0x1A1B1F)
    static let surface = adaptive(light: 0xFCFCFD, dark: 0x24252A)
    static let inset = adaptive(light: 0xEBECF0, dark: 0x303137)
    static let border = adaptive(light: 0xDCDDE3, dark: 0x3B3D44)
    static let text = adaptive(light: 0x25252A, dark: 0xF1F1F5)
    static let caption = adaptive(light: 0x575862, dark: 0xB8BAC4)
    static let accent = adaptive(light: 0xA71933, dark: 0xFF7A80)
    static let accentBackground = adaptive(light: 0xF8E5E8, dark: 0x3C282E)
    static let secondaryButtonFill = Color(red: 0.28, green: 0.19, blue: 0.22)
    static let controlTint = Color(red: 0.70, green: 0.10, blue: 0.22)

    private static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255,
                           blue: Double(hex & 255) / 255, alpha: 1)
        })
    }

    static func shortName(_ name: String) -> String {
        let prefix = "HyperX "
        return name.lowercased().hasPrefix(prefix.lowercased()) ? String(name.dropFirst(prefix.count)) : name
    }

    static func connectionLabel(for fingerprint: DeviceFingerprint) -> String? {
        guard fingerprint.isPulsefireHasteWireless else { return nil }
        return fingerprint.isWiredPulsefireHaste ? String(localized: "USB cable") : String(localized: "Wireless receiver")
    }
}

extension View {
    func secondarySettingsButton() -> some View {
        buttonStyle(.borderedProminent).tint(DeviceTheme.secondaryButtonFill)
    }

    func devicePanel(radius: CGFloat = 12) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius)
        return background(DeviceTheme.surface, in: shape)
            .overlay { shape.strokeBorder(DeviceTheme.border).allowsHitTesting(false).accessibilityHidden(true) }
    }
}

struct DeviceIcon: View {
    let systemImage: String
    var size: CGFloat = 34
    var accented = false

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.47, weight: .medium))
            .foregroundStyle(accented ? DeviceTheme.accent : DeviceTheme.caption)
            .frame(width: size, height: size)
            .background(accented ? DeviceTheme.accentBackground : DeviceTheme.inset,
                        in: RoundedRectangle(cornerRadius: size * 0.28))
            .accessibilityHidden(true)
    }
}

struct DeviceHeading<Trailing: View>: View {
    let title: String
    let context: String
    let systemImage: String
    @ViewBuilder let trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 12) {
            DeviceIcon(systemImage: systemImage, size: 40, accented: true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 18, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(context)
                    .font(.caption)
                    .foregroundStyle(DeviceTheme.caption)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing()
        }
        .padding(14)
        .devicePanel()
    }
}

extension RGBColor {
    var swiftUIColor: Color {
        let rgb = clamped()
        return Color(.sRGB, red: Double(rgb.red) / 255, green: Double(rgb.green) / 255, blue: Double(rgb.blue) / 255)
    }
}
