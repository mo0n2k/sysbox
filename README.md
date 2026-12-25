# sysbox

A small live system monitor that sits on your Mac's desktop, above the
wallpaper and behind your windows. Inspired by Conky.

> Early development. CPU and RAM work now; see the [roadmap](ROADMAP.md) for
> what comes next. This is not related to the Sysbox container runtime.

## Screenshots

_Coming soon._

## What works now

- **CPU:** total, each performance and efficiency core, load average, history
- **RAM:** used, total, memory pressure, swap, history
- Drag the panel anywhere. It remembers its position and shows on all Spaces.
- From the menu bar icon: lock it in place (clicks pass through), snap it to the
  nearest corner or edge center, float it on top, turn modules on or off, quit
- Refreshes every 2 seconds and pauses while the display sleeps
- Follows the system's Reduce Transparency setting
- Never needs an admin password. A stat that can't be read shows `n/a`.

## Requirements

macOS 15 or later on Apple silicon.

## Build

You need Apple's Command Line Tools (`xcode-select --install`), not the full Xcode.

```bash
git clone https://github.com/mo0n2k/sysbox.git
cd sysbox
scripts/build-app.sh
open .build/sysbox.app
```

Run the tests with `scripts/test.sh`.

## Add a module

1. Make a folder in `Sources/sysbox/Modules/` with a reader (collects data), a
   module class that implements `StatModule`, and a SwiftUI view.
2. Add the module to the list in `Sources/sysbox/Core/ModuleRegistry.swift`.

The menu, the on/off setting and the refresh timer pick it up from there.
[AGENTS.md](AGENTS.md) has the details; `Modules/RAM` is a good example to copy.

## License

[MIT](LICENSE)
