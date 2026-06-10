# ax-audit

A tiny toolkit for auditing the VoiceOver accessibility of **native macOS apps** — even
closed-source, sandboxed, App-Store-signed ones — by reading the same accessibility tree
that VoiceOver itself consumes.

Most accessibility checks read source or markup. Native macOS apps don't expose that, and
their real accessibility state only exists at runtime. These tools query the live
**Accessibility (AX) API**, so the findings are ground truth: exactly what a VoiceOver
user hears, not an inference from code.

## Why this exists

You can't fix what you can't measure. When a button reads as the wrong name, or a slider
announces only "slider, 7" with no label, that's invisible to a sighted tester and to any
source-level linter. Walking the live AX tree surfaces it precisely, and the same walk
works whether or not you have the source.

## What's here

| Tool | Purpose |
|------|---------|
| `tools/axdump.swift` | Walk every window of a running app and print each element's role, title, description, value, and help — flagging interactive controls (buttons, sliders, text fields, steppers…) that have **no accessible name**. |
| `tools/axpress.swift` | Press a button by matching its title/description, via `AXUIElementPerformAction`. Used to drive an app into the state you need to audit. |
| `tools/axselectrow.swift` | Select the first row of a table (e.g. a chooser/list), to reach a screen that only renders after a selection. |
| `tools/nibarchive.py` | A minimal reader for compiled `NIBArchive` (`.nib`) files — inspect where labels and tooltips actually live inside a compiled app bundle, to tell a *missing* label from a *wrong* one and find the root cause. |

## Requirements

- macOS with the Swift toolchain (`swift` — ships with Xcode / Command Line Tools).
- Python 3 for `nibarchive.py`.
- **Accessibility permission**: grant your terminal (or the process running these tools)
  access under System Settings → Privacy & Security → Accessibility. Without it the AX
  API returns nothing.

## Usage

Find the target app's PID (`pgrep -fl AppName`) or use its bundle id.

```sh
# Dump the live accessibility tree; controls with no name are marked  <<< UNLABELED
swift tools/axdump.swift <pid-or-bundle-id>

# Drive the app to the screen you want to audit
swift tools/axpress.swift <pid> "connect"        # press a button by label substring
swift tools/axselectrow.swift <pid>              # select first table row

# Inspect a compiled nib inside an app bundle
python3 tools/nibarchive.py /path/to/App.app/Contents/Resources/SomeView.nib
python3 tools/nibarchive.py .../SomeView.nib strings 3   # list string values, min length 3
```

`axdump` treats the standard window traffic-light buttons (close/minimize/zoom) as
expected — they're handled by macOS — so real defects stand out.

## Method

The repeatable audit process these tools implement is written up in
[`docs/METHODOLOGY.md`](docs/METHODOLOGY.md), using an anonymized closed-source app as the
worked example.

## A note on fixing

Auditing is read-only and safe. *Fixing* a closed-source, App-Store-signed app is a
separate, harder question — its signature, sandbox, and the fact that updates overwrite
local changes usually mean the durable fix belongs with the developer. These tools produce
the precise, evidence-backed report that makes that fix actionable.

## License

MIT — see [LICENSE](LICENSE).
