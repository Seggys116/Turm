import AppKit
import ApplicationServices

let usage = """
usage: device-hub show <device name>
       device-hub press <button title>
       device-hub window <device name>
"""
let args = Array(CommandLine.arguments.dropFirst())
guard args.count == 2 else {
    fputs(usage + "\n", stderr)
    exit(1)
}
guard AXIsProcessTrusted() else {
    fputs("Allow your terminal in System Settings > Privacy & Security > Accessibility\n", stderr)
    exit(1)
}
guard let hub = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == "com.apple.dt.Devices" }) else {
    fputs("Device Hub is not running\n", stderr)
    exit(1)
}
let root = AXUIElementCreateApplication(hub.processIdentifier)

func value(_ element: AXUIElement, _ name: String) -> AnyObject? {
    var result: AnyObject?
    return AXUIElementCopyAttributeValue(element, name as CFString, &result) == .success ? result : nil
}

func text(_ element: AXUIElement, _ name: String) -> String? {
    value(element, name) as? String
}

func first(in element: AXUIElement, depth: Int = 0, where match: (AXUIElement) -> Bool) -> AXUIElement? {
    if match(element) { return element }
    guard depth < 40, let children = value(element, kAXChildrenAttribute) as? [AXUIElement] else { return nil }
    for child in children {
        if let found = first(in: child, depth: depth + 1, where: match) { return found }
    }
    return nil
}

func waitFor(_ what: String, _ find: () -> AXUIElement?) -> AXUIElement {
    for _ in 0..<40 {
        if let element = find() { return element }
        usleep(250_000)
    }
    fputs("Device Hub has no \(what)\n", stderr)
    exit(1)
}

switch args[0] {
case "show":
    let row = waitFor("row for \(args[1])") {
        first(in: root) { element in
            text(element, kAXRoleAttribute) == "AXRow"
                && first(in: element) { text($0, kAXValueAttribute) == args[1] } != nil
        }
    }
    guard AXUIElementSetAttributeValue(row, kAXSelectedAttribute as CFString, kCFBooleanTrue) == .success else {
        fputs("Could not select \(args[1])\n", stderr)
        exit(1)
    }
case "press":
    let button = waitFor("\(args[1]) button") {
        first(in: root) { element in
            text(element, kAXRoleAttribute) == "AXButton"
                && (text(element, kAXTitleAttribute) == args[1] || text(element, kAXDescriptionAttribute) == args[1])
        }
    }
    guard AXUIElementPerformAction(button, kAXPressAction as CFString) == .success else {
        fputs("Could not press \(args[1])\n", stderr)
        exit(1)
    }
case "window":
    let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
    let hit = windows.first {
        ($0[kCGWindowOwnerPID as String] as? Int32) == hub.processIdentifier
            && ($0[kCGWindowName as String] as? String) == args[1]
    }
    guard let number = hit?[kCGWindowNumber as String] as? Int else {
        fputs("Device Hub is not showing \(args[1])\n", stderr)
        exit(1)
    }
    print(number)
default:
    fputs(usage + "\n", stderr)
    exit(1)
}
