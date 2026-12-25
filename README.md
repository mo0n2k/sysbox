# sysbox

A small live system monitor that sits on your Mac's desktop, above the
wallpaper and behind your windows. Inspired by Conky.

> Early development. You can build and style your own panel. For what comes next, see
> the [roadmap](ROADMAP.md). This is not related to the Sysbox container runtime.

## Screenshots

_Coming soon._

## What works now

- **CPU:** total, each performance and efficiency core, clock speeds, load
  average, history
- **GPU:** usage, clock speed, history
- **RAM:** used, total, memory pressure, swap, history
- **Temperature:** CPU, GPU and battery
- **Battery:** percent, state, time left, health, cycles
- **Network:** download and upload speed, totals, local IP address
- **Storage:** used, free, read and write speed
- **Power:** what the whole Mac is using, in watts
- **System:** date, time, uptime, macOS version, chip
- **Top processes:** your own processes using the most CPU and RAM
- Storage, power, system and top processes start turned off; turn them on in
  the menu. The panel uses more columns when it gets too tall for the screen.
- **Customize:** choose "customize…" in the menu to build your own panel. Drag
  parts in, drag them around, and drag them out to remove them. Changes show on
  the desktop right away, and you can undo them. Also there: °C or °F, bytes or
  bits, refresh rate and graph length.
- **Look:** the "look" tab has ready-made themes, solid, see-through, frosted or no
  background, sharp or rounded corners, an outline that can be open like a terminal menu, colors, fonts, text
  size, spacing and width. Save your own themes, or
  share them as small JSON files.
- **Layout:** one panel with as many columns as you like, or a panel for each stat
  that you place on its own. Ready-made layouts: everything, compact, graphs and wide.
- **Side by side:** values that belong together also fit on one line, such as
  `41.0 KB/s up / 2.14 MB/s down`. Pick "up / down" and the like in the customize
  window.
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

1. Make a folder in `Sources/sysbox/Modules/` with a reader (collects data) and a
   module class that implements `StatModule` and lists the parts it shows.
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
  Single spots can be hotter. The GPU shows `idle` while it is switched off.
- **Power** is the Mac's own reading of its total use, including the display.
- **Battery health and cycles** come from the battery. Health is what a full
  charge holds now against what the battery was designed for, so it can differ
  by a percent or so from the figure in System Settings.

Some other numbers need a word too:

- **Time left** is macOS's own estimate, `n/a` while it is still working it out.
- **Network** counts Wi-Fi and Ethernet only. VPN traffic goes through those, so
  it is counted once. "Since boot" starts over if an adapter is unplugged.
- **Storage** is the Mac's built-in drive. Free space includes what macOS can
  clear when it needs room, as in Finder, and is checked once a minute.
- **Top processes** leaves out the system's processes, because macOS only shows
  those to an administrator. 100% is one CPU core, as in Activity Monitor. The
  list is an average over about 5 seconds, or the refresh time if that is longer.

Developed and checked on an M4. Other Apple silicon chips may show `n/a` for
clock speeds or temperatures.

## Credits

[macmon](https://github.com/vladkens/macmon) and
[Stats](https://github.com/exelban/stats) worked out how to read clock speeds
and sensors on Apple silicon. Their licenses are in [THIRD_PARTY.md](THIRD_PARTY.md).

## License

[MIT](LICENSE)
