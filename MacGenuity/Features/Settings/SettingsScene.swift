//
//  SettingsScene.swift
//  MacGenuity
//
//  The device picker combines HID peripherals and CoreAudio microphones.
//  Controls are shown according to the selected device's capabilities.
//

import SwiftUI
import AppKit

struct SettingsScene: View {
    let settings: AppSettings
    let viewModel: DeviceViewModel
    let presetStore: PresetStore
    @EnvironmentObject private var updater: AppUpdater
    @State private var selectedTab = SettingsTab.devices

    var body: some View {
        GeometryReader { viewport in
            SettingsPages(selection: selectedTab, settings: settings, viewModel: viewModel,
                          presetStore: presetStore, updater: updater)
                .frame(width: viewport.size.width, height: viewport.size.height)
                .clipped()
        }
        .frame(minWidth: 760, idealWidth: 840, minHeight: 540, idealHeight: 640)
        .background(DeviceTheme.background)
        .toolbar {
            ToolbarItem(placement: .principal) {
                SettingsTabBar(selection: $selectedTab)
            }
        }
    }
}

private enum SettingsTab: Int, CaseIterable {
    case devices, general, about

    var title: LocalizedStringKey {
        switch self {
        case .devices: return "Devices"
        case .general: return "General"
        case .about: return "About"
        }
    }
}

private struct SettingsTabBar: View {
    @Binding var selection: SettingsTab
    @Namespace private var highlight
    @FocusState private var focusedTab: SettingsTab?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            ForEach(SettingsTab.allCases, id: \.self) { tab in
                Button { selection = tab } label: {
                    Text(tab.title)
                        .font(.body.weight(.medium))
                        .padding(.horizontal, 15)
                        .frame(height: 28)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .focused($focusedTab, equals: tab)
                .background {
                    if tab == selection {
                        Capsule()
                            .fill(.primary.opacity(0.14))
                            .matchedGeometryEffect(id: "selection", in: highlight)
                            .allowsHitTesting(false)
                    }
                }
                .accessibilityAddTraits(tab == selection ? .isSelected : [])
            }
        }
        .padding(4)
        .fixedSize()
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.24), value: selection)
        .onMoveCommand { direction in
            guard let focusedTab, direction == .left || direction == .right,
                  let next = SettingsTab(rawValue: focusedTab.rawValue + (direction == .left ? -1 : 1))
            else { return }
            self.focusedTab = next
            selection = next
        }
    }
}

// Keep each pane's editing state while AppKit detaches inactive panes from the window.
private struct SettingsPages: NSViewControllerRepresentable {
    let selection: SettingsTab
    let settings: AppSettings
    let viewModel: DeviceViewModel
    let presetStore: PresetStore
    let updater: AppUpdater

    func makeNSViewController(context: Context) -> NSTabViewController {
        let controller = NSTabViewController()
        controller.tabStyle = .unspecified
        for tab in SettingsTab.allCases {
            let host = NSHostingController(rootView: pane(tab).tint(DeviceTheme.controlTint))
            controller.addTabViewItem(NSTabViewItem(viewController: host))
        }
        return controller
    }

    func updateNSViewController(_ controller: NSTabViewController, context: Context) {
        if controller.selectedTabViewItemIndex != selection.rawValue {
            controller.selectedTabViewItemIndex = selection.rawValue
        }
    }

    @ViewBuilder private func pane(_ tab: SettingsTab) -> some View {
        switch tab {
        case .devices: DevicesPane(viewModel: viewModel, presetStore: presetStore)
        case .general: GeneralPane(settings: settings).environmentObject(updater)
        case .about: AboutPane()
        }
    }
}

// MARK: - General

private struct GeneralPane: View {
    @ObservedObject private var scrolling = MouseScrolling.shared

    private var speedLabel: String {
        settings.scrollSpeed.formatted(.number.precision(.fractionLength(1))) + "×"
    }

    @EnvironmentObject private var updater: AppUpdater
    @ObservedObject var settings: AppSettings

    var body: some View {
        Form {
            Section("Application") {
                Picker("Theme", selection: $settings.theme) {
                    Text("Match system").tag(AppTheme.system)
                    Text("Light").tag(AppTheme.light)
                    Text("Dark").tag(AppTheme.dark)
                }
                .pickerStyle(.segmented)
                Picker("Language", selection: $settings.language) {
                    Text("System default").tag(nil as String?)
                    ForEach(AppSettings.availableLanguages, id: \.self) { code in
                        Text(verbatim: Locale(identifier: code).localizedString(forIdentifier: code) ?? code)
                            .tag(Optional(code))
                    }
                }
                .tint(.primary)
                if settings.language != settings.languageAtLaunch {
                    Button("Relaunch to apply language") { AppRelauncher.relaunch() }
                        .secondarySettingsButton()
                }
                Toggle("Launch at login", isOn: Binding(
                    get: { settings.launchAtLogin },
                    set: { settings.setLaunchAtLogin($0) }
                ))
                if let error = settings.launchAtLoginError {
                    Label(error, systemImage: "exclamationmark.circle")
                        .font(.callout)
                        .foregroundStyle(DeviceTheme.accent)
                }
                Picker("Device refresh interval", selection: $settings.refreshInterval) {
                    Text("30 sec").tag(TimeInterval(30))
                    Text("1 min").tag(TimeInterval(60))
                    Text("5 min").tag(TimeInterval(300))
                    Text("15 min").tag(TimeInterval(900))
                }
                .tint(.primary)
            }

            Section("Battery") {
                Toggle("Show percentage in the menu bar", isOn: $settings.showBatteryPercent)
                Toggle("Notify on low battery", isOn: $settings.lowBatteryWarningEnabled)
                Picker("Low-battery threshold", selection: $settings.lowBatteryThreshold) {
                    ForEach([10, 15, 20, 25, 30, 40], id: \.self) { v in
                        Text("\(v)%").tag(v)
                    }
                }
                .tint(.primary)
                .disabled(!settings.lowBatteryWarningEnabled)
            }

            Section {
                Toggle("Smooth scrolling", isOn: $settings.smoothScrolling)
                Toggle("Reverse scroll direction", isOn: $settings.reverseScrolling)
                LabeledContent("Scroll speed") {
                    HStack(spacing: 10) {
                        Slider(value: $settings.scrollSpeed, in: AppSettings.scrollSpeedRange, step: 0.1)
                            .frame(maxWidth: 190)
                            .accessibilityLabel("Scroll speed")
                            .accessibilityValue(speedLabel)
                        Text(verbatim: speedLabel)
                            .monospacedDigit()
                            .frame(minWidth: 42, alignment: .trailing)
                        Button("Reset") { settings.scrollSpeed = 1 }
                            .disabled(settings.scrollSpeed == 1)
                            .accessibilityLabel("Reset scroll speed")
                    }
                }
                if let issue = scrolling.issue {
                    VStack(alignment: .leading, spacing: 8) {
                        if issue == .needsAccessibility {
                            Text("Allow MacGenuity in Privacy & Security → Accessibility to change scrolling.")
                            Button("Open System Settings…", action: scrolling.openAccessibility)
                                .secondarySettingsButton()
                        } else {
                            Text("Couldn’t start mouse scrolling. Try again or relaunch MacGenuity.")
                            Button("Try again", action: scrolling.refresh)
                                .secondarySettingsButton()
                        }
                    }
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                    .task {
                        while !Task.isCancelled && scrolling.issue == .needsAccessibility {
                            do { try await Task.sleep(for: .seconds(2)) } catch { return }
                            scrolling.refresh()
                        }
                    }
                }
            } header: {
                Text("Mouse wheel")
            } footer: {
                Text("Applies to all mouse wheels. Trackpad gestures stay unchanged.")
            }

            Section("Software updates") {
                Toggle("Automatically check for updates", isOn: Binding(
                    get: { updater.checksAutomatically }, set: { updater.setChecksAutomatically($0) }
                ))
                Toggle("Automatically download and install", isOn: Binding(
                    get: { updater.installsAutomatically }, set: { updater.setInstallsAutomatically($0) }
                ))
                .disabled(!updater.checksAutomatically)
                Button("Check for Updates…", action: updater.check)
                    .secondarySettingsButton()
                    .disabled(!updater.canCheck)
            }

        }
        .formStyle(.grouped)
    }
}

// MARK: - Devices (sidebar + detail)

private struct DevicesPane: View {
    @ObservedObject var viewModel: DeviceViewModel
    @ObservedObject var presetStore: PresetStore

    @State private var browsedDeviceID: String?
    @FocusState private var focusedDeviceID: String?

    var body: some View {
        let devices = unifiedDevices()
        let mouse = devices.first {
            guard case .hid(let fp, _) = $0 else { return false }
            return viewModel.selectedDevice?.matchesAttachment(fp) == true
        }
        let current = devices.first { $0.id == browsedDeviceID } ?? mouse ?? devices.first

        HSplitView {
            sidebar(devices: devices, selection: Binding(
                get: { current?.id },
                set: { id in
                    guard let device = devices.first(where: { $0.id == id }) else { return }
                    if case .hid(let fp, _) = device, viewModel.registry.supportsMouseControls(fp) {
                        browsedDeviceID = nil
                        if viewModel.selectedDevice?.matchesAttachment(fp) != true {
                            Task { await viewModel.setActiveDevice(fp) }
                        }
                    } else {
                        browsedDeviceID = id
                    }
                }
            ))
            .frame(minWidth: 214, idealWidth: 238, maxWidth: 296)
            detail(for: current)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .onChange(of: devices.map(\.id)) { ids in
            if let browsedDeviceID, !ids.contains(browsedDeviceID) { self.browsedDeviceID = nil }
        }
    }

    // MARK: Sidebar

    private func sidebar(devices: [ConfigurableDevice], selection: Binding<String?>) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text("Connected devices")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button {
                    Task { await viewModel.refresh() }
                } label: {
                    Image(systemName: "arrow.clockwise").frame(width: 13)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .keyboardShortcut("r")
                .accessibilityLabel("Refresh connected devices")
                .help("Refresh devices (⌘R)")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)

            if !devices.isEmpty {
                let list = List {
                    ForEach(ConfigurableDevice.Category.allCases, id: \.self) { category in
                        let group = devices.filter { $0.category == category }
                        if !group.isEmpty {
                            Section {
                                ForEach(group) { device in
                                    let selected = selection.wrappedValue == device.id
                                    Button {
                                        selection.wrappedValue = device.id
                                    } label: {
                                        sidebarRow(device, isSelected: selected)
                                    }
                                    .buttonStyle(.plain)
                                    .focusable()
                                    .focused($focusedDeviceID, equals: device.id)
                                    .onMoveCommand { direction in
                                        moveSelection(from: device.id, direction: direction,
                                                      devices: devices, selection: selection)
                                    }
                                    .accessibilityAddTraits(selected ? .isSelected : [])
                                    .listRowBackground(Color.clear)
                                }
                            } header: {
                                Text(category.title)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(DeviceTheme.caption)
                            }
                        }
                    }
                }
                .listStyle(.sidebar)
                .scrollContentBackground(.hidden)
                if #available(macOS 14, *) {
                    list.focusEffectDisabled()
                } else {
                    list
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(DeviceTheme.background)
    }

    private func moveSelection(from id: String, direction: MoveCommandDirection,
                               devices: [ConfigurableDevice], selection: Binding<String?>) {
        guard direction == .up || direction == .down else { return }
        let ordered = ConfigurableDevice.Category.allCases.flatMap { category in
            devices.filter { $0.category == category }
        }
        guard let index = ordered.firstIndex(where: { $0.id == id }) else { return }
        let next = index + (direction == .up ? -1 : 1)
        guard ordered.indices.contains(next) else { return }
        focusedDeviceID = ordered[next].id
        selection.wrappedValue = ordered[next].id
    }

    private func sidebarRow(_ device: ConfigurableDevice, isSelected: Bool) -> some View {
        HStack(spacing: 8) {
            DeviceIcon(systemImage: device.iconName, size: 28, accented: isSelected)
            VStack(alignment: .leading, spacing: 3) {
                Text(DeviceTheme.shortName(device.displayName))
                    .font(.callout.weight(isSelected ? .semibold : .medium))
                    .foregroundStyle(DeviceTheme.text)
                    .lineLimit(2)
                if let subtitle = subtitle(for: device) {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(DeviceTheme.caption)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(5)
        .background {
            RoundedRectangle(cornerRadius: 8)
                .fill(isSelected ? DeviceTheme.accentBackground : .clear)
        }
        .overlay {
            if focusedDeviceID == device.id {
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(DeviceTheme.accent, lineWidth: 2)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .help(device.displayName)
    }

    private func subtitle(for device: ConfigurableDevice) -> String? {
        switch device {
        case .hid(let fp, _):
            let connection = DeviceTheme.connectionLabel(for: fp)
            guard let port = fp.locationID, viewModel.configurableDevices.contains(where: {
                $0.product == fp.product && $0.locationID != fp.locationID
                    && (!fp.isPulsefireHasteWireless || $0.productID == fp.productID)
            }) else { return connection }
            let portID = String(format: "0x%08X", port)
            let portLabel = String(localized: "USB port \(portID)")
            return connection.map { "\($0) · \(portLabel)" } ?? portLabel
        case .microphone(let mic):
            if mic.isDefaultInput { return String(localized: "Default input") }
            return mic.muteStatus
        }
    }

    // MARK: Detail

    @ViewBuilder
    private func detail(for device: ConfigurableDevice?) -> some View {
        if let device {
            switch device {
            case .hid(let fp, _):
                HIDDeviceDetail(
                    fingerprint: fp,
                    viewModel: viewModel,
                    presetStore: presetStore
                )
                .id(fp.attachmentKey)
            case .microphone(let mic):
                MicrophoneDetail(microphone: mic, viewModel: viewModel)
            }
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        DeviceHeading(title: String(localized: "No devices connected"), context: String(localized: "Connect a HyperX mouse or microphone."),
                      systemImage: "cable.connector") {
            EmptyView()
        }
        .frame(maxWidth: 360)
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Selection plumbing

    /// Build the deduped, sorted device list. Audio devices that have a
    /// matching HID interface (same product name, e.g. a QuadCast appearing
    /// as both HID and CoreAudio) are kept on the audio side because that
    /// entry has more user-actionable data (volume, mute, sample rate).
    private func unifiedDevices() -> [ConfigurableDevice] {
        let mics = viewModel.microphones.map { ConfigurableDevice.microphone($0) }
        let micNames = Set(viewModel.microphones.map { $0.displayName.lowercased() })

        let hids = viewModel.configurableDevices.compactMap { fp -> ConfigurableDevice? in
            // Drop the HID interface if a microphone with the same product
            // name is already in the list — same physical device, different
            // bus.
            let lower = fp.lowercaseProduct
            if !lower.isEmpty, micNames.contains(where: { $0.contains(lower) || lower.contains($0) }) {
                return nil
            }
            return .hid(fp, hasteID: viewModel.hasteDeviceIDs[fp.attachmentKey])
        }

        return mics + hids
    }
}

// MARK: - HID device detail

private struct HIDDeviceDetail: View {
    let fingerprint: DeviceFingerprint
    @ObservedObject var viewModel: DeviceViewModel
    @ObservedObject var presetStore: PresetStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                let active = viewModel.activeProfile.flatMap { $0.fingerprint.matchesAttachment(fingerprint) ? $0 : nil }
                DeviceHeading(title: DeviceTheme.shortName(fingerprint.product.isEmpty ? String(localized: "HyperX device") : fingerprint.product),
                              context: DeviceTheme.connectionLabel(for: fingerprint) ?? (active == nil ? String(localized: "Device settings") : String(localized: "Mouse settings")),
                              systemImage: active != nil ? "computermouse" : ConfigurableDevice.hid(fingerprint).iconName) {
                    if active != nil, let battery = viewModel.battery {
                        Label("\(battery.percent)%", systemImage: battery.symbol)
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(DeviceTheme.caption)
                            .fixedSize()
                            .accessibilityLabel(battery.accessibilityLabel)
                    }
                }

                if let active {
                    if let error = viewModel.lastError {
                        Label(error, systemImage: "info.circle")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                    if active.capabilities.contains(.lighting) {
                        LightingSection(viewModel: viewModel, presetStore: presetStore)
                    }
                    if active.capabilities.contains(.dpiProfiles) {
                        DPISection(viewModel: viewModel)
                    }
                    if active.capabilities.contains(.buttons) {
                        ButtonsSection(viewModel: viewModel)
                    }
                    if active.capabilities.contains(.battery) {
                        CollapsibleSection(title: "Battery history", systemImage: "chart.xyaxis.line") {
                            BatteryHistorySection(history: viewModel.history)
                        }
                    }
                } else {
                    connectionStatus
                }
                CollapsibleSection(title: "Device details", systemImage: "info.circle") {
                    Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 8) {
                        if active != nil, let info = viewModel.info {
                            if let firmware = info.pairedMouseFirmware {
                                GridRow {
                                    Text("Mouse firmware")
                                    Text(firmware).monospacedDigit()
                                }
                            }
                            GridRow {
                                Text(fingerprint.isPulsefireHasteWireless && fingerprint.productID == 0x028E ? "Receiver firmware" : "Firmware")
                                Text(info.firmware).monospacedDigit()
                            }
                        }
                        GridRow {
                            Text("USB vendor / product")
                            Text("\(Hex.u16(fingerprint.vendorID)) / \(Hex.u16(fingerprint.productID))")
                                .font(.system(.body, design: .monospaced))
                        }
                        if active != nil, let updated = viewModel.lastUpdate {
                            GridRow {
                                Text("Last battery reading")
                                Text(updated, style: .time)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }

    @ViewBuilder
    private var connectionStatus: some View {
        if !viewModel.registry.supportsMouseControls(fingerprint) {
            Text("Settings are unavailable for this device.")
                .foregroundStyle(.secondary)
        } else if viewModel.selectedDevice?.matchesAttachment(fingerprint) == true,
                  viewModel.status == .permissionRequired {
            InputMonitoringHelp()
        } else if viewModel.selectedDevice?.matchesAttachment(fingerprint) == true,
                  case .error(let message) = viewModel.status {
            Text(message).foregroundStyle(.secondary)
        } else if viewModel.selectedDevice?.matchesAttachment(fingerprint) == true,
                  viewModel.status == .disconnected {
            Text("Waiting for the mouse receiver.").foregroundStyle(.secondary)
        } else {
            ProgressView("Connecting to mouse…").controlSize(.small)
        }
    }
}

private struct BatteryHistorySection: View {
    @ObservedObject var history: BatteryHistory

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if history.samples.count >= 2, let first = history.samples.first, let last = history.samples.last {
                HStack {
                    Text(history.trend.label).font(.callout)
                    Spacer()
                    Text("\(last.percent)%").monospacedDigit()
                }
                BatterySparkline(samples: history.samples, lineColor: DeviceTheme.accent,
                                 fillColor: DeviceTheme.accent.opacity(0.12))
                    .frame(height: 52)
                HStack {
                    Text(first.date, style: .time)
                    Spacer()
                    Text(last.date, style: .time)
                }
                .font(.caption).foregroundStyle(.secondary)
            } else {
                Text("Collecting battery readings…").foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Lighting (capability-gated)

private struct LightingSection: View {
    @ObservedObject var viewModel: DeviceViewModel
    @ObservedObject var presetStore: PresetStore

    @State private var effect: LEDEffect = .staticColor
    @State private var target: LEDTarget = .logo
    @State private var color: RGBColor = PresetColor.red.rgb
    @State private var brightness: Double = 100
    @State private var opacity: Double = 255
    @State private var speed: Double = 0
    @State private var includeHasteProbe: Bool = false
    /// Preview changes immediately, then save once the user stops editing.
    @State private var liveStream: Bool = true
    @State private var presetName: String = ""
    @State private var editingColour = false
    private var onboard: Bool { viewModel.activeProfile?.fingerprint.isPulsefireHasteWireless == true }

    @State private var streamTask: Task<Void, Never>?
    @State private var hydratedState: DeviceLightingState?

    var body: some View {
        CollapsibleSection(title: "Lighting", systemImage: "lightbulb", onFirstExpansion: hydrate) {
            editor
        }
        .onReceive(NotificationCenter.default.publisher(for: .deviceDidChange)) { _ in
            hydrate()
        }
        .onChange(of: color) { _ in scheduleLiveUpdate() }
        .onChange(of: opacity) { _ in scheduleLiveUpdate() }
        .onChange(of: brightness) { _ in scheduleLiveUpdate() }
        .onChange(of: speed) { _ in scheduleLiveUpdate() }
        .onChange(of: effect) { _ in scheduleLiveUpdate() }
        .onChange(of: target) { _ in scheduleLiveUpdate() }
        .onChange(of: includeHasteProbe) { _ in scheduleLiveUpdate() }
        .onChange(of: liveStream) { enabled in
            if enabled { scheduleLiveUpdate() } else { streamTask?.cancel() }
        }
        .onDisappear { streamTask?.cancel() }
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 12) {
            modePicker
            if !onboard || effect != .spectrum { colorEditor }
            slidersAndOptions
            applyRow
            presetsSection
        }
    }

    private var modePicker: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                Text("Effect")
                    .accessibilityHidden(true)
                Picker("Effect", selection: $effect) {
                    ForEach(onboard ? [.staticColor, .breathing, .spectrum, .triggerFade] : LEDEffect.allCases) {
                        Text(onboard ? $0.name : $0.title).tag($0)
                    }
                }
                .labelsHidden()
                .tint(.white)
                .background(DeviceTheme.secondaryButtonFill, in: RoundedRectangle(cornerRadius: 6))
                .frame(maxWidth: 260)
                Spacer()
            }
            if !onboard && !effect.isVerified {
                Label("This effect is not verified against captured NGENUITY traffic — behaviour is firmware-specific.",
                      systemImage: "exclamationmark.triangle")
                    .font(.system(size: 11))
                    .foregroundStyle(.orange)
            }
        }
    }

    private var colorEditor: some View {
        HStack(spacing: 8) {
            Text("Colour").frame(width: 90, alignment: .leading)
            Button { editingColour.toggle() } label: {
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 3).fill(color.swiftUIColor).frame(width: 22, height: 16)
                    Text("#\(color.hexString)").monospaced()
                }
            }
            .secondarySettingsButton()
            .accessibilityLabel("Edit lighting colour")
            .accessibilityValue(color.hexString)
            .popover(isPresented: $editingColour) {
                InteractiveColorPicker(color: $color, presetStore: presetStore).padding().frame(width: 330)
            }
        }
    }

    private var slidersAndOptions: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text("Brightness").frame(width: 90, alignment: .leading)
                SettingsSlider(value: $brightness, range: 0...100)
                    .accessibilityLabel("Brightness")
                Text("\(Int(brightness))%")
                    .frame(width: 40, alignment: .trailing).monospacedDigit()
            }

            if effect.usesSpeed {
                HStack(spacing: 8) {
                    Text("Speed").frame(width: 90, alignment: .leading)
                    SettingsSlider(value: $speed, range: 0...100)
                        .accessibilityLabel("Effect speed")
                    Text("\(Int(speed))%")
                        .frame(width: 40, alignment: .trailing).monospacedDigit()
                }
            }

            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Live preview")
                    Text(liveStream ? "Changes are saved automatically." : "Use Apply lighting to save changes.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("Live preview", isOn: $liveStream)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }

            DisclosureGroup("Advanced") {
                VStack(alignment: .leading, spacing: 8) {
                    if !onboard {
                        Picker("Lighting zone", selection: $target) {
                            ForEach(LEDTarget.allCases) { Text($0.title).tag($0) }
                        }
                        .fixedSize()
                    }
                    HStack(spacing: 8) {
                        Text("Colour intensity").frame(width: 100, alignment: .leading)
                        SettingsSlider(value: $opacity, range: 0...255)
                            .accessibilityLabel("Colour intensity")
                        Text("\(Int((opacity / 255 * 100).rounded()))%")
                            .frame(width: 40, alignment: .trailing).monospacedDigit()
                    }
                    .help("Scale the RGB colour independently of device brightness.")
                    if effect == .staticColor, viewModel.activeProfile?.capabilities.contains(.hasteDirect) == true {
                        Toggle("Experimental direct colour", isOn: $includeHasteProbe)
                        Text("Uses a continuous colour stream. Leave off for normal static lighting; some firmware may pulse in this mode.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.top, 8)
            }
        }
        .font(.system(size: 12))
    }

    private var applyRow: some View {
        HStack {
            Button {
                streamTask?.cancel()
                Task { await viewModel.applyLighting(state: snapshotState()) }
            } label: {
                Label("Apply lighting", systemImage: "lightbulb")
            }
            .buttonStyle(.borderedProminent)
            .disabled(viewModel.activeProfile == nil)

            Spacer()

            if let message = viewModel.lightingMessage {
                Text(message)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func snapshotState() -> DeviceLightingState {
        DeviceLightingState(
            target: target,
            effect: effect,
            color: color,
            brightness: Int(brightness.rounded()),
            opacity: Int(opacity.rounded()),
            speed: Int(speed.rounded()),
            includeHasteProbe: includeHasteProbe
        )
    }

    private var presetsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Presets").font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
            if presetStore.presets.isEmpty {
                Text("Save the current configuration as a named preset to recall it later.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            } else {
                List {
                    ForEach(presetStore.presets) { preset in
                        presetRow(preset)
                    }
                    .onDelete { indices in
                        for index in indices.sorted(by: >) {
                            presetStore.remove(presetStore.presets[index])
                        }
                    }
                }
                .listStyle(.bordered)
                .frame(minHeight: 100, maxHeight: 180)
            }

            HStack(spacing: 8) {
                TextField("New preset name", text: $presetName)
                    .textFieldStyle(.roundedBorder)
                Button("Save") {
                    let trimmed = presetName.trimmingCharacters(in: .whitespaces)
                    guard !trimmed.isEmpty else { return }
                    let preset = LightingPreset(name: trimmed, state: snapshotState())
                    presetStore.add(preset)
                    presetName = ""
                }
                .secondarySettingsButton()
                .disabled(presetName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func presetRow(_ preset: LightingPreset) -> some View {
        let effect = onboard && preset.lightingState.effect == .spectrumAlt ? LEDEffect.spectrum : preset.lightingState.effect
        return HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 3)
                .fill(preset.lightingState.color.swiftUIColor)
                .frame(width: 14, height: 14)
                .overlay(
                    RoundedRectangle(cornerRadius: 3)
                        .stroke(Color.secondary.opacity(0.4), lineWidth: 0.5)
                )
            VStack(alignment: .leading, spacing: 0) {
                Text(preset.name).font(.system(size: 12, weight: .medium))
                Text("\(onboard ? effect.name : effect.title) · \(preset.lightingState.color.hexString) · α=\(preset.lightingState.opacity)")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                loadEditor(preset.lightingState)
            } label: {
                Image(systemName: "arrow.up.right.circle")
            }
            .buttonStyle(.borderless)
            .help("Load preset into editor")

            Button {
                applyPreset(preset)
            } label: {
                Image(systemName: "play.fill")
            }
            .buttonStyle(.borderless)
            .help("Apply preset on device")

            Button {
                presetStore.remove(preset)
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.red)
            .help("Delete preset")
        }
        .padding(.vertical, 2)
        .contextMenu {
            Button("Load into editor") {
                loadEditor(preset.lightingState)
            }
            Button("Apply") { applyPreset(preset) }
            Divider()
            Button("Delete", role: .destructive) { presetStore.remove(preset) }
        }
    }

    private func hydrate() {
        loadEditor(viewModel.currentDeviceState.lighting)
    }

    private func applyPreset(_ preset: LightingPreset) {
        loadEditor(preset.lightingState)
        Task { await viewModel.applyPreset(preset) }
    }

    private func loadEditor(_ s: DeviceLightingState) {
        streamTask?.cancel()
        target = s.target
        effect = onboard && s.effect == .spectrumAlt ? .spectrum : s.effect
        color = s.color
        brightness = Double(s.brightness)
        opacity = Double(s.opacity)
        speed = Double(s.speed)
        includeHasteProbe = !onboard && s.includeHasteProbe
        hydratedState = snapshotState()
    }

    private func scheduleLiveUpdate() {
        let state = snapshotState()
        streamTask?.cancel()
        guard liveStream, state != hydratedState, let fingerprint = viewModel.activeProfile?.fingerprint else { return }
        streamTask = Task { [weak viewModel] in
            try? await Task.sleep(nanoseconds: 30_000_000)
            guard !Task.isCancelled,
                  viewModel?.activeProfile?.fingerprint == fingerprint else { return }
            hydratedState = state
            await viewModel?.applyLighting(state: state, persist: false)
        }
    }

}

// MARK: - DPI (capability-gated)

private struct DPISection: View {
    @ObservedObject var viewModel: DeviceViewModel

    @State private var dpiEditor = DPIEditorState()
    @State private var editingColourIndex: Int?
    private var onboard: Bool { viewModel.activeProfile?.fingerprint.isPulsefireHasteWireless == true }

    var body: some View {
        CollapsibleSection(title: "DPI", systemImage: "scope", onFirstExpansion: hydrate) {
            editor
        }
        .onReceive(NotificationCenter.default.publisher(for: .deviceDidChange)) { _ in
            hydrate()
        }
        .onChange(of: viewModel.reportedDPI) { readback in
            if let readback { dpiEditor.receive(readback.normalized(forHasteWireless: onboard)) }
        }
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Choose an active level. Enabled levels cycle with the mouse’s DPI button. Apply saves sensitivity and indicator colours.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            levelsList
            footer
            if let message = viewModel.dpiMessage {
                Text(message).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var levelsList: some View {
        VStack(spacing: 4) {
            ForEach(dpiEditor.draft.levels.indices, id: \.self) { idx in
                levelRow(index: idx)
            }
        }
    }

    private func levelRow(index: Int) -> some View {
        let level = dpiEditor.draft.levels[index]
        let isActive = level.index == dpiEditor.draft.activeProfile
        let canSelectImmediately = (viewModel.reportedDPI ?? viewModel.currentDeviceState.dpi).isEnabled(level.index)
        let selectionHelp: LocalizedStringKey = !canSelectImmediately ? "Select this level, then click Apply"
            : (isActive ? "Active DPI level" : "Make active")
        let dpiBinding = Binding<Double>(
            get: { Double(dpiEditor.draft.levels[index].dpi) },
            set: { dpiEditor.draft.levels[index].dpi = DeviceDPIState.clampDPI(Int($0.rounded()), forHasteWireless: onboard) }
        )
        let enabledBinding = Binding<Bool>(
            get: { dpiEditor.draft.levels[index].enabled },
            set: { enabled in
                guard enabled || dpiEditor.draft.levels.filter({ $0.enabled }).count > 1 else { return }
                dpiEditor.draft.levels[index].enabled = enabled
                if !enabled, dpiEditor.draft.activeProfile == level.index {
                    dpiEditor.draft.activeProfile = dpiEditor.draft.levels.first(where: { $0.enabled })?.index ?? dpiEditor.draft.activeProfile
                }
            }
        )

        return HStack(spacing: 10) {
            Button {
                guard canSelectImmediately else {
                    // Newly enabled slots remain local until Apply writes the bitmap.
                    dpiEditor.draft.activeProfile = level.index
                    return
                }
                let pickedColor = dpiEditor.draft.levels[index].color
                Task {
                    if await viewModel.selectDPIProfile(level.index, previewColor: pickedColor),
                       dpiEditor.draft.isEnabled(level.index) {
                        dpiEditor.draft.activeProfile = level.index
                    }
                }
            } label: {
                Image(systemName: isActive ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(isActive ? Color.accentColor : Color.secondary)
                    .font(.system(size: 16))
            }
            .buttonStyle(.plain)
            .disabled(!level.enabled)
            .accessibilityLabel("Select DPI level \(level.index)")
            .accessibilityValue(isActive ? "Active" : "Inactive")
            .help(selectionHelp)

            Text("DPI \(level.index)")
                .font(.system(size: 12, weight: isActive ? .semibold : .regular))
                .frame(width: 50, alignment: .leading)
                .foregroundStyle(level.enabled ? .primary : .secondary)

            SettingsSlider(value: dpiBinding, range: (onboard ? 200.0 : 50.0)...16_000, step: onboard ? 100 : 50)
                .disabled(!level.enabled)
                .accessibilityLabel("DPI level \(level.index) sensitivity")
                .accessibilityValue("\(level.dpi) DPI")
                .frame(maxWidth: .infinity)

            Text("\(level.dpi)")
                .font(.system(size: 12, design: .monospaced))
                .frame(width: 56, alignment: .trailing)
                .monospacedDigit()
                .foregroundStyle(level.enabled ? .primary : .secondary)

            colorWell(for: index)
                .disabled(!level.enabled)

            Toggle("Enable DPI level \(level.index)", isOn: enabledBinding)
                .toggleStyle(.switch)
                .controlSize(.mini)
                .labelsHidden()
                .disabled(level.enabled && dpiEditor.draft.levels.filter(\.enabled).count == 1)
                .help("Enable / disable this level in the on-mouse DPI cycle")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isActive ? Color.accentColor.opacity(0.10) : Color.clear)
        )
    }

    private func colorWell(for index: Int) -> some View {
        let c = dpiEditor.draft.levels[index].color
        return Button { editingColourIndex = index } label: {
            RoundedRectangle(cornerRadius: 3)
                .fill(c.swiftUIColor)
                .frame(width: 22, height: 15)
        }
        .accessibilityLabel("DPI level \(dpiEditor.draft.levels[index].index) indicator colour")
        .accessibilityValue(c.hexString)
        .popover(isPresented: Binding(get: { editingColourIndex == index },
                                      set: { if !$0 { editingColourIndex = nil } })) {
            InteractiveColorPicker(color: $dpiEditor.draft.levels[index].color, presetStore: viewModel.presetStore)
                .padding().frame(width: 330)
        }
    }

    private var footer: some View {
        HStack {
            Group {
                if dpiEditor.hasChanges {
                    Text("Click Apply to save DPI changes")
                } else {
                    Text("Active: DPI \(dpiEditor.draft.activeProfile) (\(dpiEditor.draft.levels.first(where: { $0.index == dpiEditor.draft.activeProfile })?.dpi ?? 0))")
                }
            }
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            Spacer()
            Button("Reset") {
                dpiEditor.draft = .default
            }
            .secondarySettingsButton()

            Button {
                Task {
                    await viewModel.applyDPIBatch(levels: dpiEditor.draft.levels,
                                                  activeProfile: dpiEditor.draft.activeProfile)
                }
            } label: {
                Label("Apply", systemImage: "scope")
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private func hydrate() {
        dpiEditor = DPIEditorState(confirmed: (viewModel.reportedDPI ?? viewModel.currentDeviceState.dpi)
            .normalized(forHasteWireless: onboard))
        editingColourIndex = nil
    }

}

/// Snap the value without asking SwiftUI to lay out hundreds of discrete steps.
private struct SettingsSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 1

    var body: some View {
        Slider(value: Binding(get: { value }, set: { setValue($0) }), in: range)
            .focusable()
            .onMoveCommand { direction in
                switch direction {
                case .up, .right: setValue(value + step)
                case .down, .left: setValue(value - step)
                default: break
                }
            }
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: setValue(value + step)
                case .decrement: setValue(value - step)
                @unknown default: break
                }
            }
    }

    private func setValue(_ proposed: Double) {
        let snapped = range.lowerBound + ((proposed - range.lowerBound) / step).rounded() * step
        let next = min(range.upperBound, max(range.lowerBound, snapped))
        if next != value { value = next }
    }
}

// MARK: - Collapsible section wrapper

/// Generic disclosure container used by every per-device feature pane.
/// Defaults to collapsed so a freshly-opened device shows just a list of
/// chevrons — the user picks what they want to edit instead of being
/// dumped into a wall of controls.
private struct CollapsibleSection<Content: View>: View {
    let title: LocalizedStringKey
    let systemImage: String
    var onFirstExpansion: (() -> Void)? = nil
    @ViewBuilder let content: () -> Content

    @State private var isExpanded = false
    @State private var hasExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                // Avoid animating the layout of native pickers and sliders.
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    if !hasExpanded {
                        onFirstExpansion?()
                        hasExpanded = true
                    }
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: systemImage)
                        .foregroundStyle(DeviceTheme.accent)
                        .frame(width: 20)
                        .accessibilityHidden(true)
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                .padding(14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")

            if isExpanded {
                Divider().padding(.horizontal, 14)
                content().padding(14)
            }
        }
        .devicePanel()
    }
}

// MARK: - Buttons (capability-gated)

private struct ButtonsSection: View {
    @ObservedObject var viewModel: DeviceViewModel

    /// Local edit copy. Hydrated from per-device store on appear and
    /// device-switch; pushed back via `apply`.
    @State private var assignments: [PhysicalButton: ButtonAction] = [:]
    @State private var editedButtons: Set<PhysicalButton> = []
    @State private var applying = false

    var body: some View {
        CollapsibleSection(title: "Buttons", systemImage: "rectangle.grid.2x2", onFirstExpansion: hydrate) {
            editor
        }
        .onReceive(NotificationCenter.default.publisher(for: .deviceDidChange)) { _ in
            hydrate()
        }
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Choose an action for each button, then click Apply to save your changes to the mouse.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            ForEach(PhysicalButton.remappable, id: \.rawValue) { button in
                buttonRow(button)
            }

            footer
        }
    }

    private func buttonRow(_ button: PhysicalButton) -> some View {
        let current = assignments[button] ?? ButtonAction.factoryDefault(for: button)
        return HStack(spacing: 10) {
            Image(systemName: button.iconName)
                .frame(width: 22)
                .foregroundStyle(.secondary)
            Text(button.title)
                .font(.system(size: 12, weight: .medium))
                .frame(width: 110, alignment: .leading)

            Menu {
                Picker("Action for \(button.title)", selection: bindingFor(button: button)) {
                    if case .macNavigation = current {
                        Text(current.title).tag(current).disabled(true)
                    }
                    Section("Mouse") {
                        ForEach(ButtonAction.MouseFunctionCode.allCases) { code in
                            Text(code.title).tag(ButtonAction.mouseButton(code))
                        }
                    }
                    Text("DPI cycle").tag(ButtonAction.dpiToggle)
                    Section("Media") {
                        ForEach(ButtonAction.MediaFunctionCode.allCases) { code in
                            Text(code.title).tag(ButtonAction.media(code))
                        }
                    }
                }
                .pickerStyle(.inline)
            } label: {
                Text(current.title).frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: 220)
            .accessibilityLabel("Action for \(button.title)")
            .accessibilityValue(current.title)

            Spacer(minLength: 0)

            // Inline restore-default chevron — quick way to undo a mistake
            // without scrolling to the footer.
            if current != ButtonAction.factoryDefault(for: button) {
                Button {
                    setAction(.factoryDefault(for: button), for: button)
                } label: {
                    Image(systemName: "arrow.uturn.backward.circle")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.borderless)
                .help("Restore factory default for this button")
            }
        }
        .padding(.vertical, 2)
    }

    private var footer: some View {
        HStack {
            if let message = viewModel.buttonsMessage {
                Text(message)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Restore defaults") {
                for button in PhysicalButton.remappable {
                    setAction(.factoryDefault(for: button), for: button)
                }
            }
            .secondarySettingsButton()

            Button {
                let payload = PhysicalButton.remappable.filter(editedButtons.contains).map { button in
                    ButtonAssignment(
                        button: button,
                        action: assignments[button] ?? ButtonAction.factoryDefault(for: button)
                    )
                }
                applying = true
                Task {
                    if await viewModel.applyButtonAssignments(payload) {
                        for entry in payload where assignments[entry.button] == entry.action {
                            editedButtons.remove(entry.button)
                        }
                    }
                    applying = false
                }
            } label: {
                Label("Apply", systemImage: "checkmark.seal")
            }
            .buttonStyle(.borderedProminent)
            .disabled(editedButtons.isEmpty || applying)
        }
    }

    private func bindingFor(button: PhysicalButton) -> Binding<ButtonAction> {
        Binding<ButtonAction>(
            get: { assignments[button] ?? ButtonAction.factoryDefault(for: button) },
            set: { setAction($0, for: button) }
        )
    }

    private func setAction(_ action: ButtonAction, for button: PhysicalButton) {
        assignments[button] = action
        editedButtons.insert(button)
    }

    private func hydrate() {
        let s = viewModel.currentDeviceState.buttons
        var map: [PhysicalButton: ButtonAction] = [:]
        for button in PhysicalButton.remappable {
            map[button] = s.action(for: button)
        }
        assignments = map
        editedButtons.removeAll()
    }
}

// MARK: - Microphone detail

private struct MicrophoneDetail: View {
    let microphone: MicrophoneInfo
    @ObservedObject var viewModel: DeviceViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                header
                controlsSection
                propertiesSection
                castHardwareSection
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }

    private var header: some View {
        DeviceHeading(title: DeviceTheme.shortName(microphone.displayName),
                      context: microphone.isDefaultInput ? String(localized: "Default input") : String(localized: "Microphone"),
                      systemImage: "mic") {
            EmptyView()
        }
    }

    private var controlsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Audio controls").font(.headline)

            MicrophoneMuteControls(microphone: microphone, viewModel: viewModel)
            if microphone.needsSystemUnmute {
                Text(microphone.hardwareMuted == false
                     ? "The SoloCast is on. Apps such as Google Meet can still see the macOS mute."
                     : "macOS reports this input as muted to apps such as Google Meet.")
                    .font(.caption).foregroundStyle(.secondary)
            } else if microphone.isSoloCast && microphone.hardwareMuted == nil {
                Text("Use the touch sensor on top of the SoloCast to mute or unmute it.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            // Volume slider. `volumePercent` is `nil` on mics that route
            // gain through hardware only — show a note instead of a
            // dead slider.
            if let volume = microphone.volumePercent {
                HStack(spacing: 8) {
                    Image(systemName: "speaker.wave.1.fill")
                        .foregroundStyle(.secondary)
                        .frame(width: 18)
                    Slider(value: Binding(
                        get: { Double(volume) },
                        set: { newValue in
                            viewModel.setMicrophoneVolume(Int(newValue.rounded()), for: microphone)
                        }
                    ), in: 0...100, step: 1)
                    .accessibilityLabel("Microphone input volume")
                    .accessibilityValue("\(volume)%")
                    .disabled(!microphone.canSetVolume)
                    Text("\(volume)%")
                        .font(.system(size: 11, design: .monospaced))
                        .monospacedDigit()
                        .frame(width: 38, alignment: .trailing)
                }
            } else {
                Label("Input volume is not exposed by CoreAudio",
                      systemImage: "dial.medium")
                    .font(.caption)
                    .foregroundStyle(DeviceTheme.caption)
            }

            if let message = viewModel.microphoneMessages[microphone.id] {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(DeviceTheme.caption)
            }
        }
        .padding(12)
        .devicePanel()
    }

    private var propertiesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Hardware info").font(.headline)
            propertyRow(label: "UID", value: microphone.uid)
            if let rate = MicrophoneInfo.hertz(microphone.sampleRate) {
                propertyRow(label: "Sample rate", value: "\(rate) Hz")
            }
            propertyRow(label: "Input streams", value: "\(microphone.inputStreamCount)")
        }
        .padding(12)
        .devicePanel()
    }

    @ViewBuilder
    private var castHardwareSection: some View {
        if microphone.isQuadCast2S {
            QuadCast2SAdvancedControls(microphone: microphone, viewModel: viewModel)
        } else if microphone.isCastFamily && !microphone.isSoloCast {
            VStack(alignment: .leading, spacing: 6) {
                Label("Hardware controls unavailable for this model",
                      systemImage: "info.circle")
                    .font(.system(size: 12, weight: .medium))
                Text("Audio controls are available above. This microphone's lighting controller uses a different protocol from the QuadCast 2 S and is not driven by MacGenuity yet.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .devicePanel()
        }
    }

    private func propertyRow(label: LocalizedStringKey, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label)
                .font(.caption)
                .foregroundStyle(DeviceTheme.caption)
                .frame(width: 110, alignment: .leading)
            Text(value)
                .font(.caption.monospaced())
                .foregroundStyle(DeviceTheme.caption)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 0)
        }
    }
}

// MARK: - About

private struct AboutPane: View {
    private let config = DonationService.shared.config

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 8) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable().interpolation(.high).frame(width: 84, height: 84).accessibilityHidden(true)
                    Text("MacGenuity")
                        .font(.title2.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                    if let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String {
                        Text(version).font(.caption.monospacedDigit()).foregroundStyle(DeviceTheme.caption)
                    }
                    Text("Open-source monitor for HyperX devices on macOS")
                        .font(.callout)
                        .foregroundStyle(DeviceTheme.caption)
                        .multilineTextAlignment(.center)
                    HStack(spacing: 14) {
                        Link("GitHub", destination: URL(string: "https://github.com/loujessler/MacGenuity")!)
                        Link("Release notes", destination: URL(string: "https://github.com/loujessler/MacGenuity/releases")!)
                    }
                    .font(.callout)
                    .padding(.top, 4)
                    .foregroundStyle(DeviceTheme.accent)
                }
                .frame(maxWidth: .infinity)
                .padding(16)
                .devicePanel()

                if ![config.usdt_polygon, config.usdt_trc20, config.btc].allSatisfy(\.isEmpty) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Support development")
                            .font(.headline)
                            .accessibilityAddTraits(.isHeader)
                        if !config.usdt_polygon.isEmpty {
                            DonationRow(title: "USDT Polygon (PoS)", value: config.usdt_polygon, network: .polygon)
                        }
                        if !config.usdt_trc20.isEmpty {
                            DonationRow(title: "USDT TRON (TRC20)", value: config.usdt_trc20, network: .tron)
                        }
                        if !config.btc.isEmpty {
                            DonationRow(title: "Bitcoin", value: config.btc, network: .bitcoin)
                        }
                    }
                    .padding(14)
                    .devicePanel()
                }
                Text("MIT License").font(.caption).foregroundStyle(DeviceTheme.caption)
            }
            .frame(maxWidth: 520)
            .padding(16)
            .frame(maxWidth: .infinity)
        }
    }
}

private struct DonationRow: View {
    let title: String
    let value: String
    let network: DonationNetwork

    @State private var copied = false

    var shortValue: String {
        let prefix = value.prefix(6)
        let suffix = value.suffix(4)
        return "\(prefix)...\(suffix)"
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.callout.weight(.medium))

                Text(shortValue)
                    .font(.caption.monospaced())
                    .foregroundStyle(DeviceTheme.caption)
            }

            Spacer()

            if let explorer = network.explorer(for: value) {
                if network == .bitcoin, let wallet = URL(string: "bitcoin:" + value),
                   NSWorkspace.shared.urlForApplication(toOpen: wallet) != nil {
                    Link(destination: wallet) { Image(systemName: "wallet.pass") }
                        .accessibilityLabel("Open in wallet")
                        .help("Open in wallet")
                }
                Link(destination: explorer) { Image(systemName: "arrow.up.right.square") }
                    .accessibilityLabel("Open \(title) address")
                    .help("Open in explorer")
            }

            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(value, forType: .string)

                copied = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                    copied = false
                }
            } label: {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .accessibilityLabel("Copy \(title) address")
            .accessibilityValue(copied ? "Copied" : "")
            .help(copied ? "Address copied" : "Copy address")
        }
    }
}
