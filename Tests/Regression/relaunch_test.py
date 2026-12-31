"""Test the real Launch Services handoff with an isolated app and a slow quit."""
import argparse
import pathlib
import plistlib
import re
import shutil
import subprocess
import tempfile
import time
import uuid

ROOT = pathlib.Path(__file__).resolve().parents[2]
FIXTURE = r'''
import AppKit

@main @MainActor
final class RelaunchFixture: NSObject, NSApplicationDelegate {
    static let delegate = RelaunchFixture()
    let directory = Bundle.main.bundleURL.deletingLastPathComponent()

    static func main() {
        let app = NSApplication.shared
        app.delegate = delegate
        app.run()
    }

    func checkTrayClicks() {
        let item = NSStatusBar.system.statusItem(withLength: 28)
        defer { NSStatusBar.system.removeStatusItem(item) }
        let button = item.button!
        let window = button.window!
        window.contentView?.layoutSubtreeIfNeeded()
        let point = button.convert(NSPoint(x: button.bounds.midX, y: button.bounds.midY), to: nil)
        func click(_ type: NSEvent.EventType, _ flags: NSEvent.ModifierFlags = []) -> NSEvent {
            NSEvent.mouseEvent(with: type, location: point, modifierFlags: flags,
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!
        }
        precondition(MenuBarContextMenu.contextButton(for: click(.rightMouseDown)) === button)
        precondition(MenuBarContextMenu.contextButton(for: click(.leftMouseDown, .control)) === button)
        precondition(MenuBarContextMenu.contextButton(for: click(.leftMouseDown)) == nil)
        precondition(MenuBarContextMenu.contextButton(for: click(.rightMouseUp)) == nil)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let marker = directory.appendingPathComponent("first")
        let pid = ProcessInfo.processInfo.processIdentifier
        let settings = AppSettings()
        if let previous = try? String(contentsOf: marker, encoding: .utf8), let oldPID = Int32(previous) {
            precondition(settings.theme == .dark && NSApp.appearance?.name == .darkAqua)
            settings.theme = .light
            precondition(NSApp.appearance?.name == .aqua)
            settings.theme = .system
            precondition(AppSettings().theme == .system && NSApp.appearance == nil)
            precondition(settings.smoothScrolling && !settings.reverseScrolling && settings.scrollSpeed == 1.7)
            settings.scrollSpeed = 1
            settings.reverseScrolling = true
            settings.smoothScrolling = false
            let reloaded = AppSettings()
            precondition(!reloaded.smoothScrolling && reloaded.reverseScrolling && reloaded.scrollSpeed == 1)
            precondition(settings.language == "de")
            precondition(String(localized: "Language") == "Sprache")
            settings.language = nil
            precondition(AppSettings().language == nil)
            let result = oldPID != pid && kill(oldPID, 0) == -1 && errno == ESRCH ? "ok" : "overlap"
            checkTrayClicks()
            let menu = MenuBarContextMenu.makeMenu()
            let quit = menu.items.first!
            precondition(quit.title == "MacGenuity beenden" && quit.keyEquivalent == "q")
            precondition(quit.action == #selector(NSApplication.terminate(_:)) && quit.target === NSApp)
            try! result.write(to: directory.appendingPathComponent("result"), atomically: true, encoding: .utf8)
            menu.performActionForItem(at: 0)
        } else {
            precondition(settings.theme == .system && NSApp.appearance == nil)
            settings.theme = .dark
            precondition(NSApp.appearance?.name == .darkAqua)
            precondition(settings.language == nil)
            precondition(!settings.smoothScrolling && !settings.reverseScrolling)
            precondition(settings.scrollSpeed == 1)
            settings.scrollSpeed = 1.7
            settings.smoothScrolling = true
            settings.language = "de"
            try! String(pid).write(to: marker, atomically: true, encoding: .utf8)
            AppRelauncher.relaunch(resetInputMonitoring: FileManager.default.fileExists(
                atPath: directory.appendingPathComponent("reset").path))
        }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}
'''

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--reset", action="store_true", help="also exercise tccutil on the isolated test bundle")
args = parser.parse_args()
# tccutil looks up the bundle by ID. Launch Services excludes system temp directories from that lookup.
with tempfile.TemporaryDirectory(dir=pathlib.Path.home() if args.reset else None) as tmp:
    work = pathlib.Path(tmp)
    app = work / "Relaunch Check.app"
    contents = app / "Contents"
    binary = contents / "MacOS" / "RelaunchCheck"
    binary.parent.mkdir(parents=True)
    for localization in (ROOT / "MacGenuity/Resources").glob("*.lproj"):
        shutil.copytree(localization, contents / "Resources" / localization.name)
    (contents / "Info.plist").write_bytes(plistlib.dumps(dict(
        CFBundleDevelopmentRegion="en",
        CFBundleIdentifier="io.github.loujessler.macgenuity.relaunch-test." + uuid.uuid4().hex,
        CFBundleExecutable=binary.name, CFBundlePackageType="APPL", LSUIElement=True)))
    source = work / "Fixture.swift"
    source.write_text(FIXTURE)
    subprocess.run(["swiftc", "-parse-as-library", str(source),
                    str(ROOT / "MacGenuity/Features/MenuBar/MenuBarContextMenu.swift"),
                    str(ROOT / "MacGenuity/Infrastructure/System/AppSettings.swift"),
                    str(ROOT / "MacGenuity/Infrastructure/System/AppRelauncher.swift"),
                    str(ROOT / "MacGenuity/Shared/Logger.swift"), "-o", str(binary)], check=True)
    subprocess.run(["codesign", "--sign", "-", str(app)], check=True)
    if args.reset:
        (work / "reset").touch()
    errors = work / "stderr"
    subprocess.run(["open", "-g", "-n", "--stderr", str(errors), str(app)], check=True)
    result = work / "result"
    for _ in range(200):
        if result.exists():
            break
        time.sleep(0.1)
    if not result.is_file():
        # A failed reset can leave the fixture displaying its recovery alert.
        binary.unlink()
        subprocess.run(["pkill", "-f", "^" + re.escape(str(binary.resolve())) + "( |$)"])
        raise AssertionError("The replacement app did not launch. " + errors.read_text().strip())
    assert result.read_text() == "ok", "The old and replacement processes overlapped"
    print("Relaunch passed with a new PID after the old process exited")
