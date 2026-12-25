# sysbox

A macOS desktop system monitor. Swift 6 and SwiftUI in a borderless AppKit
panel, built with SwiftPM. No third-party dependencies, no WidgetKit.

## Commands

- `scripts/test.sh`: run the tests
- `scripts/build-app.sh`: build and ad hoc sign `sysbox.app`
- `SYSBOX_SNAPSHOT=/path/panel.png scripts/test.sh --filter newReadings`: save the panel as an image
- `SYSBOX_SNAPSHOT_CUSTOMIZE=/path/window.png scripts/test.sh --filter dragging`: save
  the customize window as an image
- `SYSBOX_SNAPSHOT_THEMES=/path/themes.png scripts/test.sh --filter renderThemes`: save
  every theme on three wallpapers as an image
- `SYSBOX_COMPARE=1 scripts/test.sh --filter printHardware`: print raw sensors,
  speed tables and state names
- `SYSBOX_COMPARE=10 scripts/test.sh --filter printReadings`: print readings
  averaged over 10 seconds, to hold against `top` and `vm_stat`

Output goes to `.build`. Set `SYSBOX_BUILD_DIR` to put it somewhere else.

## Architecture

- `App/`: launch, the desktop window, its placement, the menu bar menu
- `Core/`: `StatModule` (the shared interface) and `StatElement` (one part of a
  module, such as its number, bar, graph or a row), `ModuleRegistry` (the one list
  of modules), `Monitor` (timer), `Settings`, `Format`, `History`
- `Customize/`: the customize window. `Customizer` makes every change to the panel's
  content, also from the menu, so that it applies at once and can be undone
- `UI/`: `Theme`, the panel's background, and the shared pieces (header, row, bar, graph)
- `Modules/<Name>/`: one folder per stat
- `PrivateAPI/`: the only place for undocumented Apple APIs: `IOReport` (time in
  each performance state), `FrequencyTable` (what speed each state is), `SMC` and
  `TemperatureKeys` (sensors), `PowerSensor`, `BatteryRegistry`

`Monitor` calls `refresh()` on every module that is on and visible every 1, 2, 5 or 10
seconds, so rates must use the real time between readings. Each
module holds its latest values and is `@Observable`, so its view redraws.
Speeds from growing counters go through `ByteRates`, and values that rarely change
or are slow to read through `SlowValue`.

`AppDelegate` stops the monitor while the panel is fully covered, on another
Space or the display sleeps. `CoverCheck` corrects macOS where it wrongly
calls the covered panel visible. Nothing is read then, and graphs show a gap as long
as the pause.

GPU usage is active time from IOReport, not the `Device Utilization %` that
Activity Monitor uses: it is a true average over the refresh and comes from the
same sample as the clock speed. The two were within a few points of each other
on an M4.

## Adding a module

1. `Modules/<Name>/<Name>Reader.swift`: reads the system. No UI, returns `nil` on failure.
2. `<Name>Usage.swift`: calculations as plain functions on values, with tests.
3. `<Name>Module.swift`: implements `StatModule`, holds the latest values and lists
   its elements, built from the pieces in `UI/Components.swift`.
4. Add it to `ModuleRegistry.makeAll()`.

An element with `replaces` starts hidden and stands in for others, such as two
values on one line (`PairRow`). Its text always has the same length.

## Rules

- Never show a guessed number. A failed reading is `nil` and shows as `n/a`.
- Modules that are off must not read anything.
- Changing values must not change the panel's size. Each element's `kind` gives its
  height, and `ThemeViewTests` checks that against the real view in many themes.
- The look comes from the `theme` in the environment, never from fixed numbers.
- `DesktopPanel` shows one `PanelWindow`, or one per module. `CoverCheck` looks at each,
  and `Monitor.show` reads only the modules whose panel can be seen.
- Theme files are untrusted: `Theme(dictionary:)` ignores bad values and limits the rest.
- Never show the local IP address in tests, logs or screenshots.
- The saved layout lists removed elements too, so that an element added by a newer
  version shows up. A new layout format gets a new key, `panel.layout.v2`, and
  reads the old one.
- Handle the mouse with `DragSurface`, not SwiftUI gestures, which don't react to
  the simulated events in the tests. Test windows are invisible (`alphaValue = 0`).
- No sudo, no helper tools.
- Settings: one key per setting, read with a fallback. Never rename a key, a module `id` or an element `id`.
- Don't use `@State`. In the macOS 27 SDK it is a macro whose plugin ships only
  with Xcode, and sysbox must build with the Command Line Tools. Use an
  `@Observable` class, with `@Bindable` for bindings.
- Stay very lightweight. sysbox must not slow the Mac down or drain the battery.
  Average under 1% of one CPU core with all default modules on, and do nothing
  while the panel can't be seen. Keep handles open between refreshes, never spawn
  processes, and measure before and after adding a module.
- Draw with `ShapeDrawing`, not `Canvas`. Each `Canvas` gets its own Metal surface,
  which was a third of the app's CPU time.
- Private API readers return `nil` when a library, key or table is missing or the
  numbers don't fit together, for example more states than speeds.
- Credit any source that private API code is based on, and respect its license.
- Never commit secrets or personal info: names, emails, serial numbers, home
  folder paths, IP addresses.
