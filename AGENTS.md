# sysbox

A macOS desktop system monitor. Swift 6 and SwiftUI in a borderless AppKit
panel, built with SwiftPM. No third-party dependencies, no WidgetKit.

## Commands

- `scripts/test.sh`: run the tests
- `scripts/build-app.sh`: build and ad hoc sign `sysbox.app`
- `SYSBOX_SNAPSHOT=/path/panel.png scripts/test.sh --filter newReadings`: save the panel as an image
- `SYSBOX_COMPARE=10 scripts/test.sh --filter printReadings`: print readings
  averaged over 10 seconds, to hold against `top` and `vm_stat`

Output goes to `.build`. Set `SYSBOX_BUILD_DIR` to put it somewhere else.

## Architecture

- `App/`: launch, the desktop window, its placement, the menu bar menu
- `Core/`: `StatModule` (the shared interface), `ModuleRegistry` (the one list
  of modules), `Monitor` (timer), `Settings`, `Format`, `History`
- `UI/`: `Theme` and the shared pieces (header, row, bar, graph)
- `Modules/<Name>/`: one folder per stat
- `PrivateAPI/`: the only place for undocumented Apple APIs. Empty so far.

`Monitor` calls `refresh()` on every enabled module every 2 seconds. Each
module holds its latest values and is `@Observable`, so its view redraws.

## Adding a module

1. `Modules/<Name>/<Name>Reader.swift`: reads the system. No UI, returns `nil` on failure.
2. `<Name>Usage.swift`: calculations as plain functions on values, with tests.
3. `<Name>Module.swift`: implements `StatModule` and holds the latest values.
4. `<Name>View.swift`: built from the pieces in `UI/Components.swift`.
5. Add it to `ModuleRegistry.makeAll()`.

## Rules

- Never show a guessed number. A failed reading is `nil` and shows as `n/a`.
- Modules that are off must not read anything.
- Changing values must not change the panel's size.
- No sudo, no helper tools.
- Settings: one key per setting, read with a fallback. Never rename a key or a module `id`.
- Don't use `@State`. In the macOS 27 SDK it is a macro whose plugin ships only
  with Xcode, and sysbox must build with the Command Line Tools. Use an
  `@Observable` class, with `@Bindable` for bindings.
- Average CPU use should stay under 1%.
- Credit any source that private API code is based on, and respect its license.
- Never commit secrets or personal info: names, emails, serial numbers, home
  folder paths, IP addresses.
