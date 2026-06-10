import Cocoa
import ApplicationServices

// AX tree dumper: prints role, title, description, identifier, value, frame for every element
// Usage: swift axdump.swift <bundle-id-or-pid>

func str(_ el: AXUIElement, _ attr: String) -> String? {
    var v: CFTypeRef?
    guard AXUIElementCopyAttributeValue(el, attr as CFString, &v) == .success else { return nil }
    if let s = v as? String { return s }
    if let n = v as? NSNumber { return n.stringValue }
    return nil
}

func frame(_ el: AXUIElement) -> String {
    var posRef: CFTypeRef?, sizeRef: CFTypeRef?
    var pt = CGPoint.zero, sz = CGSize.zero
    if AXUIElementCopyAttributeValue(el, kAXPositionAttribute as CFString, &posRef) == .success,
       let pv = posRef, CFGetTypeID(pv) == AXValueGetTypeID() {
        AXValueGetValue(pv as! AXValue, .cgPoint, &pt)
    }
    if AXUIElementCopyAttributeValue(el, kAXSizeAttribute as CFString, &sizeRef) == .success,
       let sv = sizeRef, CFGetTypeID(sv) == AXValueGetTypeID() {
        AXValueGetValue(sv as! AXValue, .cgSize, &sz)
    }
    return "(\(Int(pt.x)),\(Int(pt.y)) \(Int(sz.width))x\(Int(sz.height)))"
}

func dump(_ el: AXUIElement, depth: Int, path: String) {
    let role = str(el, kAXRoleAttribute) ?? "?"
    let title = str(el, kAXTitleAttribute) ?? ""
    let desc = str(el, kAXDescriptionAttribute) ?? ""
    let ident = str(el, "AXIdentifier") ?? ""
    let value = str(el, kAXValueAttribute) ?? ""
    let help = str(el, kAXHelpAttribute) ?? ""
    let pad = String(repeating: "  ", count: depth)
    var line = "\(pad)\(role)"
    if !title.isEmpty { line += " title='\(title)'" }
    if !desc.isEmpty { line += " desc='\(desc)'" }
    if !ident.isEmpty { line += " id='\(ident)'" }
    if !value.isEmpty && value.count < 60 { line += " value='\(value)'" }
    if !help.isEmpty { line += " help='\(help)'" }
    line += " \(frame(el))"
    // flag buttons/controls with no speakable label
    let interactive = ["AXButton", "AXCheckBox", "AXRadioButton", "AXPopUpButton",
                       "AXSlider", "AXMenuButton", "AXTextField", "AXIncrementor",
                       "AXComboBox", "AXSegmentedControl"]
    if interactive.contains(role) && title.isEmpty && desc.isEmpty {
        line += "  <<< UNLABELED"
    }
    print(line)
    var kidsRef: CFTypeRef?
    if AXUIElementCopyAttributeValue(el, kAXChildrenAttribute as CFString, &kidsRef) == .success,
       let kids = kidsRef as? [AXUIElement] {
        for (i, k) in kids.enumerated() {
            dump(k, depth: depth + 1, path: path + "/\(i)")
        }
    }
}

let arg = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "de.roskosch.MacRadioApp"
var pid: pid_t = 0
if let p = Int32(arg) {
    pid = p
} else {
    guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: arg).first else {
        print("ERROR: app \(arg) not running"); exit(1)
    }
    pid = app.processIdentifier
}
guard AXIsProcessTrusted() else {
    print("ERROR: this process lacks Accessibility permission"); exit(2)
}
let appEl = AXUIElementCreateApplication(pid)
var winsRef: CFTypeRef?
guard AXUIElementCopyAttributeValue(appEl, kAXWindowsAttribute as CFString, &winsRef) == .success,
      let wins = winsRef as? [AXUIElement] else {
    print("ERROR: cannot read windows"); exit(3)
}
print("=== pid \(pid), \(wins.count) window(s) ===")
for (i, w) in wins.enumerated() {
    print("--- window \(i) ---")
    dump(w, depth: 0, path: "w\(i)")
}
