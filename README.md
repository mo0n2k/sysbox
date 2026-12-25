# sysbox

A small live system monitor that sits on your Mac's desktop, above the
wallpaper and behind your windows. Inspired by Conky.

> Early development. CPU, GPU, RAM and temperatures work now; see the [roadmap](ROADMAP.md) for
> what comes next. This is not related to the Sysbox container runtime.

## Screenshots

_Coming soon._

## What works now

- **CPU:** total, each performance and efficiency core, clock speeds, load
  average, history
- **GPU:** usage, clock speed, history
- **RAM:** used, total, memory pressure, swap, history
- **Temperature:** CPU, GPU and battery
- Drag the panel anywhere. It remembers its position and shows on all Spaces.
- From the menu bar icon: lock it in place (clicks pass through), snap it to the
  nearest corner or edge center, float it on top, turn modules on or off, quit
- Choose how often it refreshes: every 1, 2, 5 or 10 seconds. The graphs show the
  last 60 readings, so 1 minute at 1 second and 10 minutes at 10 seconds. They
  start over when you change this.
- Light on the battery: it refreshes every 2 seconds by default and does nothing at all
  while windows cover the panel or the display sleeps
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

## How it reads your Mac

CPU and RAM use, swap and load average come from public macOS functions. Apple
has no public way to read these, so sysbox uses undocumented ones:

- **Clock speeds** are averages over each refresh, counting only the
  time the cores or GPU were running. `idle` means nothing ran at all.
- **GPU usage** is the share of the refresh in which the GPU was running, at any
  speed. A low percentage at a low clock speed is very little work.
- **CPU and GPU temperatures** are averages of several sensors in the chip.
  Single spots can be hotter.

Developed and checked on an M4. Other Apple silicon chips may show `n/a` for
clock speeds or temperatures.

## Credits

[macmon](https://github.com/vladkens/macmon) and
[Stats](https://github.com/exelban/stats) worked out how to read clock speeds
and sensors on Apple silicon. Their licenses are in [THIRD_PARTY.md](THIRD_PARTY.md).

## License

[MIT](LICENSE)
