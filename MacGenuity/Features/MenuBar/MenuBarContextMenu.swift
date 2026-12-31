import AppKit

@MainActor
enum MenuBarContextMenu {
    // MenuBarExtra owns the button and its primary action. Intercept only
    // secondary clicks in its window, without monitoring other applications.
    private static var monitor: Any?

    static func install() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.rightMouseDown, .leftMouseDown]) { event in
            guard let button = contextButton(for: event) else { return event }
            NSMenu.popUpContextMenu(makeMenu(), with: event, for: button)
            return nil
        }
    }

    static func contextButton(for event: NSEvent) -> NSStatusBarButton? {
        guard event.type == .rightMouseDown ||
                (event.type == .leftMouseDown && event.modifierFlags.contains(.control)),
              let content = event.window?.contentView else { return nil }
        // The status item owns a dedicated window. Include the padding around
        // the icon, where hitTest can return the container instead of the button.
        return statusButton(in: content)
    }

    private static func statusButton(in view: NSView) -> NSStatusBarButton? {
        if let button = view as? NSStatusBarButton { return button }
        for child in view.subviews {
            if let button = statusButton(in: child) { return button }
        }
        return nil
    }

    static func makeMenu() -> NSMenu {
        let menu = NSMenu()
        let quit = menu.addItem(withTitle: String(localized: "Quit MacGenuity"),
                                action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        return menu
    }
}
