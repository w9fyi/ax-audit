import Cocoa
import ApplicationServices
// Select first row of first AXTable in target app's first window, then optionally press a button.
func attr(_ el: AXUIElement, _ a: String) -> CFTypeRef? {
    var v: CFTypeRef?; AXUIElementCopyAttributeValue(el, a as CFString, &v); return v
}
func role(_ el: AXUIElement) -> String { (attr(el, kAXRoleAttribute) as? String) ?? "" }
func findTable(_ el: AXUIElement) -> AXUIElement? {
    if role(el) == "AXTable" { return el }
    if let kids = attr(el, kAXChildrenAttribute) as? [AXUIElement] {
        for k in kids { if let t = findTable(k) { return t } }
    }
    return nil
}
let pid = pid_t(CommandLine.arguments[1])!
let app = AXUIElementCreateApplication(pid)
guard let wins = attr(app, kAXWindowsAttribute) as? [AXUIElement] else { exit(1) }
for w in wins {
    if let table = findTable(w), let rows = attr(table, kAXRowsAttribute) as? [AXUIElement], let first = rows.first {
        let r = AXUIElementSetAttributeValue(table, kAXSelectedRowsAttribute as CFString, [first] as CFArray)
        print("select row -> \(r == .success ? "ok" : "fail \(r.rawValue)")")
        exit(0)
    }
}
print("no table"); exit(2)
