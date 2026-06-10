import Cocoa
import ApplicationServices

// Press a button in target app by matching its AXDescription or AXTitle substring.
// Usage: swift axpress.swift <pid> <substring>
func str(_ el: AXUIElement, _ attr: String) -> String? {
    var v: CFTypeRef?
    guard AXUIElementCopyAttributeValue(el, attr as CFString, &v) == .success else { return nil }
    return v as? String
}
func search(_ el: AXUIElement, _ needle: String) -> AXUIElement? {
    let role = str(el, kAXRoleAttribute) ?? ""
    let t = (str(el, kAXTitleAttribute) ?? "") + "|" + (str(el, kAXDescriptionAttribute) ?? "")
    if role == "AXButton" && t.lowercased().contains(needle.lowercased()) { return el }
    var kidsRef: CFTypeRef?
    if AXUIElementCopyAttributeValue(el, kAXChildrenAttribute as CFString, &kidsRef) == .success,
       let kids = kidsRef as? [AXUIElement] {
        for k in kids { if let f = search(k, needle) { return f } }
    }
    return nil
}
let pid = pid_t(CommandLine.arguments[1])!
let needle = CommandLine.arguments[2]
let app = AXUIElementCreateApplication(pid)
var winsRef: CFTypeRef?
AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &winsRef)
guard let wins = winsRef as? [AXUIElement] else { print("no windows"); exit(1) }
for w in wins {
    if let btn = search(w, needle) {
        let r = AXUIElementPerformAction(btn, kAXPressAction as CFString)
        print("pressed '\(needle)' -> \(r == .success ? "ok" : "fail \(r.rawValue)")")
        exit(0)
    }
}
print("button matching '\(needle)' not found"); exit(2)
