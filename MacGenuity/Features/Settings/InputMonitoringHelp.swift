import SwiftUI

struct InputMonitoringHelp: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                DeviceIcon(systemImage: "lock.shield", accented: true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Allow Input Monitoring")
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    Text("Enable MacGenuity in System Settings, then relaunch to connect your mouse.")
                        .font(.callout)
                        .foregroundStyle(DeviceTheme.caption)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack(spacing: 8) {
                Button("Open System Settings…", action: HIDPermission.openSystemSettings)
                    .buttonStyle(.borderedProminent)
                Button("Relaunch") { AppRelauncher.relaunch() }
                    .buttonStyle(.bordered)
            }
            DisclosureGroup("Already enabled?") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("If access still fails, reset the permission and enable it again after relaunching.")
                        .font(.callout)
                        .foregroundStyle(DeviceTheme.caption)
                    Button("Reset Access & Relaunch") { AppRelauncher.relaunch(resetInputMonitoring: true) }
                }
                .padding(.top, 4)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .tint(DeviceTheme.controlTint)
    }

    @MainActor private static var helpWindow: NSWindow?

    @MainActor
    static func show(for model: DeviceViewModel) {
        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        helpWindow = window
        window.title = String(localized: "Input Monitoring")
        let content = InputMonitoringHelp()
            .padding(16)
            .devicePanel()
            .padding(12)
            .frame(width: 392, alignment: .leading)
            .background(DeviceTheme.background)
            .onReceive(model.$status) { [weak window] status in
                if status != .permissionRequired { window?.close() }
            }
        window.contentViewController = NSHostingController(rootView: content)
        window.center()
        // Keep the native authorization prompt in front when it is pending.
        if model.accessState == .unknown {
            window.orderFront(nil)
        } else {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
        }
    }
}
