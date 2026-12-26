# sysbox

A macOS desktop system monitor. Swift 6 and SwiftUI in a borderless AppKit
panel, built with SwiftPM. Sparkle, for updates, is the only
dependency; don't add others. No WidgetKit.

## Commands

- `scripts/test.sh`: run the tests
- `scripts/build-app.sh`: build and ad hoc sign `sysbox.app`
- `SYSBOX_SCREENSHOTS=$PWD/docs scripts/test.sh --filter Screenshots`: make the README's
  pictures again, with sample data
- `scripts/release.sh`: build the zip, checksum and signed `appcast.xml` for a release
- `scripts/test-update.py --build`: update a test copy of the app for real, and check that
  tampered, wrongly signed, cut-off and older updates are refused
- `scripts/make-icon.swift`: draws `Resources/AppIcon.icns`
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

- `App/`: launch, the desktop window, its placement, the menu bar menu, `Updater`, `LoginItem`,
  `AppLocation` (offers to copy the app to Applications when it runs from a temporary place)
- `Core/`: `StatModule` (the shared interface) and `StatElement` (one part of a
  module, such as its number, bar, graph or a row), `ModuleRegistry` (the one list
  of modules), `Monitor` (timer), `Settings`, `Format`, `History`
- `Customize/`: the customize window. `Customizer` makes every change to the panel's
  content, also from the menu, so that it applies at once and can be undone
- `UI/`: `Theme`, the panel's background, and the shared pieces (header, row, bar, graph)
- `Modules/<Name>/`: one folder per stat
- `PrivateAPI/`: the only place for undocumented Apple APIs: `IOReport` (time in
  each performance state), `FrequencyTable` (what speed each state is), `SMC` and
  `TemperatureKeys` (sensors), `PowerSensor`, `BatteryRegistry`, `PowerSourceList` (batteries of accessories)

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

A module that lists a changing number of things has a fixed number of places (`Places` and
`.meters(4)`, as in `DevicesModule`), and says how many are left out.

An element that would make existing panels larger gets `startsHidden`, so an update never changes
anyone's layout.

An element with `replaces` starts hidden and stands in for others, such as two
values on one line (`PairRow`). Its text always has the same length.

## Releasing

1. Put the new version in `VERSION` and what changed in `CHANGELOG.md`.
2. `scripts/test.sh`, `scripts/test-update.py --build`, then `scripts/release.sh`.
3. Upload the zip, `.sha256` and `appcast.xml` from `dist` to a GitHub release tagged
   `v<version>`. Installed copies read `appcast.xml` from the latest release,
   so every release needs one.

The private signing key is in the login keychain of the Mac that makes releases (Sparkle's
`generate_keys --account sysbox`). `Resources/update-key.pub` is the public half. Never change
it: installed copies accept only updates signed with the matching key. Never print,
copy or commit the private key.

## Rules

- Never show a guessed number. A failed reading is `nil` and shows as `n/a`.
- Modules that are off must not read anything.
- Changing values must not change the panel's size. Each element's `kind` gives its
  height, and `ThemeViewTests` checks that against the real view in many themes.
- The look comes from the `theme` in the environment, never from fixed numbers.
- A theme is only data: its special parts (bar and graph style, torn edge, glow, dots) are settings
  in `Theme` that work with any theme, so never check for a theme's name. New ones are off by default
  and keep the file version, so that older copies of sysbox can still read the file.
- Motion: `Theme.activeMotion` says what moves, from the look or the theme's choice, and the `isAnimated` switch
  whether anything may. Loops are Core Animation (`Loop`) with a low frame rate, never a timer or SwiftUI
  animation, and start only when `motion` in the environment says so. `MotionPermit` and `CoverCheck` stop them.
  Every frame makes WindowServer draw the panel again, so measure WindowServer and the GPU too, on a visible panel.
  Measured on an M4 with 1.1.1 (GPU use and whole-Mac power, animated against still): outline +33 points and +1.8 W, outline with
  glow +38 and +2.2 W, neon +13 and +0.3 W, the others within the noise. The cause was soft shadows (`Outline`, `Glow`),
  which every frame blurred again: 65 layers in outline, because SwiftUI gives each text in a view its own shadow. Since 1.1.2
  `compositingGroup()` makes that one shadow, and `kept` holds it as a picture (`shouldRasterize`) while something moves
  constantly. GPU time to draw a panel of 250 x 830 once, off screen: outline 11.7 ms before, 2.3 ms still and 0.6 ms while
  animated since; neon 2.9 and 0.9 ms; a theme without shadows 0.7 ms. `ShadowTests` checks that nothing goes round this.
  On a visible panel with 1.1.2, animated against still: neon +2 points of GPU and +0.1 W (six pairs), outline -1 and -0.2 W,
  outline with glow +1 and 0 W. Power without a panel varied from 5.7 to 6.5 W, so these are all noise.
  Motion never changes sizes, never shows a number that wasn't measured, and never flashes.
- Glow and shadows go only on things that don't change, such as headings and the outline.
- A panel's window is exactly as large as its visible box, so placement, snapping and `CoverCheck`
  need no corrections. What glow and shadow draw outside it goes in `PanelHalo`, a child window
  behind the panel that ignores the mouse. Never add room for an effect to the panel itself.
- Separate panels: `module.<id>.topLeft` and `.placedSize` are the user's own layout and change only when the user drags a panel,
  turns snapping on, or a new panel gets its first place. What is on the desktop is worked out from it by `PanelLayout.arrange`
  on every update and is never saved, so going back to an old look restores the old places. Anything that changes sizes must go
  through `DesktopPanel.update()`. `PanelLayoutTests` checks every pair of themes.
- Picking a theme sets `isAnimated` to `NamedTheme.isAnimated`: on only for looks made for motion, or as the user saved it.
- `DesktopPanel` shows one `PanelWindow`, or one per module. `CoverCheck` looks at each,
  and `Monitor.show` reads only the modules whose panel can be seen.
- Theme files are untrusted: `Theme(dictionary:)` ignores bad values and limits the rest.
- External drives: list them with `Mount.all()` (`MNT_NOWAIT`), which can't hang, and read them only on
  `StorageModule`'s own queue, because a failing drive can block it. Never open or watch anything on
  a drive, or it can't be ejected and won't sleep. Volume names are personal: use made-up ones in tests.
- Accessories in `PowerSourceList` carry names, addresses and serial numbers. `DeviceBattery` keeps only the
  type, level and charging state. Never show, log or commit the rest, and use made-up entries in tests.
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
