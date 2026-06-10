# Accessibility Audit Methodology

A repeatable process for auditing the VoiceOver accessibility of a native macOS app from
the outside — no source code required. The worked example below is an anonymized
closed-source, sandboxed, App-Store-signed app (a hardware-control utility); the same
process applies to any native macOS app.

## Why audit the accessibility tree directly

For native macOS/iOS apps the **accessibility tree is the source of truth**. It is what
VoiceOver reads aloud. Reading source or screenshots tells you what *should* be exposed;
reading the AX tree tells you what *is*. Auditing it directly therefore gives ground-truth
findings, and works whether or not you have the source.

## The process

1. **Characterize the target.** Inspect the app bundle: `codesign -dv --entitlements -`,
   `Info.plist`, the entitlements. Whether the app is sandboxed / App-Store-signed /
   hardened-runtime governs what kinds of fixes are even possible later — so establish it
   up front.

2. **Capture the live accessibility tree.** Walk every window with the macOS Accessibility
   API (`AXUIElementCopyAttributeValue` over `AXRole`, `AXTitle`, `AXDescription`,
   `AXValue`, `AXHelp`, `AXChildren`) and flag interactive controls (`AXButton`,
   `AXSlider`, `AXTextField`, `AXIncrementor`, …) whose name is empty. This is exactly what
   VoiceOver exposes. (`tools/axdump.swift`)

3. **Drive the app to its real state.** Defects often only appear after the app reaches a
   working screen (connected to hardware, logged in, a document open). Use the AX API to
   press buttons and select rows (`AXUIElementPerformAction`, `AXSelectedRows`) to get
   there before dumping — auditing a splash screen finds nothing.
   (`tools/axpress.swift`, `tools/axselectrow.swift`)

4. **Separate signal from noise.** Some "unlabeled" elements are handled by the OS — the
   window traffic-light buttons (close/minimize/zoom), for instance. Exclude those, then
   sort the real defects into two buckets:
   - **Wrong labels** — VoiceOver speaks a name that doesn't match the control.
   - **Missing labels** — the control has no name; VoiceOver announces only its role and
     value (e.g. "slider, 7" or "text field, 14.260").

5. **Find the root cause, not just the symptom.** For closed-source apps, parse the
   compiled `.nib` (`NIBArchive`) resources to see where labels and tooltips actually live.
   (`tools/nibarchive.py`) Two patterns recur:
   - A control with a **tooltip but no name**. Tooltips become `AXHelp`, which VoiceOver
     treats as *supplementary* — it does not replace a control's `accessibilityLabel`. So a
     tooltip-only control still reads as nameless.
   - A control **duplicated in Interface Builder** that kept the source control's
     accessibility description. The visible title, outlet, and action get updated; the
     accessibility description and tooltip get forgotten — so two different controls speak
     the same (wrong) name. Often both reference the *same* string object in the nib, which
     means the fix is to give the duplicate its own label, not to edit the shared string
     (that would mislabel the original).

6. **Assess fix feasibility honestly — separately from what's correct.** A local patch of
   a signed app may be technically possible (an ad-hoc re-signed copy can still launch),
   but it means editing compiled resources, it loses provisioning-bound entitlements, and
   every app-store update overwrites it. The *correct, durable* fix is usually the
   developer setting accessibility labels in their source. Knowing when to stop and report
   upstream is part of the method.

7. **Produce an actionable report.** For each defect record: the control, what VoiceOver
   says today, what's expected, the likely cause, and the concrete fix — set an
   `accessibilityLabel` (Identity inspector → Accessibility → Description in Interface
   Builder, or `setAccessibilityLabel:` / `setAccessibilityTitle:` in code; sliders and
   value fields also benefit from `accessibilityValueDescription`).

## Tools used

- The macOS Accessibility API via small Swift scripts — the audit engine
  (`tools/axdump.swift`, `axpress.swift`, `axselectrow.swift`).
- `codesign`, `PlistBuddy`, `strings`, `otool` for bundle/signature analysis.
- A `NIBArchive` parser to read compiled nib resources (`tools/nibarchive.py`).
- Apple's **Accessibility Inspector** (Xcode → Open Developer Tool) is the GUI equivalent
  of step 2 for quick spot checks.

## Reusable takeaways

- Audit the **accessibility tree**, not screenshots or markup — it's what VoiceOver reads.
- A **tooltip is not a name.** `AXHelp` is supplementary; controls still need an
  `accessibilityLabel`.
- **Duplicated controls** frequently carry the original's accessibility description —
  verify that title, outlet, *and* accessibility description were all updated.
- **Closed-source apps can still be audited rigorously**, and the feasibility of a local
  fix is a separate question from what the right fix is.
