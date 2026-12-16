//
//  DockPolicyManager.swift
//  MacGenuity
//
//  Toggles `NSApp.setActivationPolicy` between `.accessory` (no Dock
//  icon, menu-bar-only) and `.regular` (Dock icon + Cmd-Tab) based on
//  whether any user-facing window is open.
//
import AppKit

@MainActor
final class DockPolicyManager {
    static let shared = DockPolicyManager()

    private var observers: [NSObjectProtocol] = []
    private var installed = false

    private init() {}

    func install() {
        guard !installed else { return }
        installed = true

        DispatchQueue.main.async {
            NSApp.setActivationPolicy(.accessory)
        }

        let center = NotificationCenter.default
        for event in [NSWindow.didBecomeKeyNotification, NSWindow.willCloseNotification,
                      NSWindow.didChangeOcclusionStateNotification] {
            observers.append(center.addObserver(forName: event, object: nil, queue: .main) { [weak self] _ in
                // Defer the actor hop until a closing window has left NSApp.windows.
                Task { @MainActor in self?.update() }
            })
        }
    }

    /// Counts only "real" user-facing windows. The MenuBarExtra popover
    /// is a panel that returns `canBecomeMain == false`, so it doesn't
    /// count — without this filter the policy would flicker every time
    /// the menu opens.
    private func update() {
        let userVisible = NSApp.windows.contains { window in
            window.isVisible && window.canBecomeMain
        }
        if userVisible {
            if NSApp.activationPolicy() != .regular {
                NSApp.setActivationPolicy(.regular)
                NSApp.activate(ignoringOtherApps: true)
            }
        } else {
            if NSApp.activationPolicy() != .accessory {
                NSApp.setActivationPolicy(.accessory)
            }
        }
    }

    deinit {
        for token in observers {
            NotificationCenter.default.removeObserver(token)
        }
    }
}
