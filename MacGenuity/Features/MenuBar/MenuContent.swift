import AppKit
import SwiftUI

struct MenuContent: View {
    @ObservedObject var viewModel: DeviceViewModel
    @ObservedObject var settings: AppSettings

    @EnvironmentObject private var updater: AppUpdater
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            mouseStatus

            if !viewModel.microphones.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(viewModel.microphones.enumerated()), id: \.element.id) { index, mic in
                        if index > 0 { Divider().padding(.horizontal, 12) }
                        microphoneRow(mic)
                    }
                }
                .devicePanel()
            }

            footer
        }
        .padding(12)
        .frame(width: 360)
        .background(DeviceTheme.background)
        .tint(DeviceTheme.controlTint)
        .task { await viewModel.refresh() }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 32, height: 32)
                .accessibilityHidden(true)
            Text("MacGenuity")
                .font(.system(size: 15, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button {
                Task { await viewModel.refresh() }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .frame(width: 14)
            }
            .buttonStyle(.bordered)
            .keyboardShortcut("r")
            .accessibilityLabel("Refresh devices")
            .help("Refresh devices (⌘R)")
        }
    }

    @ViewBuilder
    private var mouseStatus: some View {
        switch viewModel.status {
        case .connected:
            if let profile = viewModel.activeProfile { mousePanel(profile) }
        case .permissionRequired:
            InputMonitoringHelp()
                .padding(12)
                .devicePanel()
        case .error(let message):
            statusPanel(String(localized: "Mouse unavailable"), detail: message, systemImage: "exclamationmark.triangle")
        case .unknown:
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text("Checking devices…").font(.callout)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .devicePanel()
        case .disconnected:
            if viewModel.microphones.isEmpty {
                statusPanel(String(localized: "No devices connected"), detail: String(localized: "Connect a HyperX mouse or microphone."),
                            systemImage: "cable.connector")
            }
        }
    }

    private func mousePanel(_ profile: ActiveProfileSnapshot) -> some View {
        let capabilities = profile.capabilities
        let showsMetrics = !capabilities.isDisjoint(with: [.battery, .dpiProfiles, .lighting])
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 9) {
                DeviceIcon(systemImage: "computermouse", size: 32, accented: true)
                VStack(alignment: .leading, spacing: 3) {
                    let name = viewModel.info?.displayName ?? profile.fingerprint.product
                    Text(name.isEmpty ? profile.displayName : DeviceTheme.shortName(name))
                        .font(.system(size: 14, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                    if let connection = DeviceTheme.connectionLabel(for: profile.fingerprint) {
                        Text(connection).font(.caption).foregroundStyle(DeviceTheme.caption)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(12)

            if viewModel.mouseAsleep {
                Divider()
                VStack(alignment: .leading, spacing: 4) {
                    Label("Mouse asleep · move it to wake", systemImage: "moon")
                    if let battery = viewModel.sleepingBattery {
                        LabeledContent("Last battery reading") {
                            Text("\(battery.percent)%").monospacedDigit()
                        }
                    }
                }
                .font(.callout)
                .foregroundStyle(DeviceTheme.caption)
                .padding(12)
            } else if showsMetrics {
                Divider()
                metrics(capabilities)
            }
        }
        .devicePanel()
    }

    private var footer: some View {
        HStack {
            Button {
                showWindow("settings")
            } label: {
                Label("Settings…", systemImage: "gearshape")
            }
            .buttonStyle(.bordered)
            .keyboardShortcut(",")
            Spacer()
            Menu {
                Button("Check for Updates…", action: updater.check)
                    .disabled(!updater.canCheck)
                    .keyboardShortcut("u")
                Button("Diagnostics…") { showWindow("diagnostics") }
                    .keyboardShortcut("d")
                Divider()
                Button("Quit MacGenuity") { NSApp.terminate(nil) }
                    .keyboardShortcut("q")
            } label: {
                Text("More")
            }
            .fixedSize()
            .accessibilityLabel("More actions")
        }
        .tint(.primary)
    }

    private func metrics(_ capabilities: DeviceCapabilities) -> some View {
        HStack(alignment: .top, spacing: 0) {
            if capabilities.contains(.battery) {
                let battery = viewModel.battery
                let charging = battery?.isCharging == true
                let low = battery.map {
                    !$0.isCharging && settings.lowBatteryWarningEnabled && $0.percent <= settings.lowBatteryThreshold
                } ?? false

                metric("Battery", icon: charging ? "bolt.fill" : "battery.50") {
                    Text(battery.map { String(localized: "\($0.percent)%") } ?? "—")
                        .monospacedDigit()
                    if charging || low {
                        Text(charging ? "Charging" : "Low battery")
                            .font(.caption)
                            .foregroundStyle(low ? DeviceTheme.accent : DeviceTheme.caption)
                    }
                }
                .accessibilityValue(battery.map { low ? String(localized: "Low battery, \($0.percent)%") : $0.accessibilityLabel } ?? String(localized: "Unavailable"))
            }
            if capabilities.contains(.dpiProfiles) {
                let state = viewModel.reportedDPI
                let dpi = state?.levels.first { $0.index == state?.activeProfile }?.dpi
                if capabilities.contains(.battery) { metricDivider }
                metric("DPI", icon: "scope") { Text(dpi.map(String.init) ?? "—").monospacedDigit() }
                    .accessibilityValue(dpi.map(String.init) ?? String(localized: "Unavailable"))
            }
            if capabilities.contains(.lighting) {
                if !capabilities.isDisjoint(with: [.battery, .dpiProfiles]) { metricDivider }
                metric("Lighting", icon: "lightbulb") { colourValue }
                    .accessibilityValue(colourText)
            }
        }
        .padding(.vertical, 12)
    }

    private var metricDivider: some View {
        Rectangle().fill(DeviceTheme.border).frame(width: 1, height: 42).accessibilityHidden(true)
    }

    private func metric<Value: View>(_ title: LocalizedStringKey, icon: String, @ViewBuilder value: () -> Value) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Label(title, systemImage: icon)
                .font(.caption.weight(.medium))
                .foregroundStyle(DeviceTheme.caption)
            value().font(.system(size: 19, weight: .semibold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
    }

    private var colourText: String {
        switch viewModel.wheelColour {
        case .single(let rgb): return "#" + rgb.hexString
        case .multicolour: return String(localized: "Multicolour")
        case .off: return String(localized: "Off")
        case nil: return String(localized: "Unavailable")
        }
    }

    @ViewBuilder private var colourValue: some View {
        switch viewModel.wheelColour {
        case .single(let rgb):
            colourSwatch(rgb.swiftUIColor)
        case .multicolour:
            colourSwatch(AngularGradient(colors: [.red, .yellow, .green, .blue, .purple, .red], center: .center))
        case .off: Text("Off")
        case nil: Text("—")
        }
    }

    private func colourSwatch(_ fill: some ShapeStyle) -> some View {
        HStack(spacing: 5) {
            Circle().fill(fill)
                .overlay(Circle().strokeBorder(DeviceTheme.border))
                .frame(width: 11, height: 11)
            Text(colourText)
                .font(.system(size: 12, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .frame(minHeight: 23, alignment: .leading)
    }

    private func statusPanel(_ title: String, detail: String, systemImage: String) -> some View {
        DeviceHeading(title: title, context: detail, systemImage: systemImage) { EmptyView() }
    }

    private func microphoneRow(_ mic: MicrophoneInfo) -> some View {
        let muted = mic.needsSystemUnmute || mic.controlMuteState == true
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 9) {
                DeviceIcon(systemImage: muted ? "mic.slash" : "mic", size: 29, accented: muted)
                Text(DeviceTheme.shortName(mic.displayName))
                    .font(.callout.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                MicrophoneMuteControls(microphone: mic, viewModel: viewModel)
            }
            if let message = viewModel.microphoneMessages[mic.id] {
                Text(message).font(.caption).foregroundStyle(DeviceTheme.caption)
            }
        }
        .padding(12)
    }

    private func showWindow(_ id: String) {
        NSApp.activate(ignoringOtherApps: true)
        openWindow(id: id)
    }
}
