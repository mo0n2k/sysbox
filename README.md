<div align="center">

<img src="docs/icon.png" width="128" alt="">

# sysbox

**A small, quiet system monitor that lives on your Mac's desktop.**

It sits above the wallpaper and behind your windows, and looks the way you want it to.

![macOS 15+](https://img.shields.io/badge/macOS-15%2B-a5d3ff?style=flat-square&labelColor=0b0d12)
![Apple silicon](https://img.shields.io/badge/Apple-silicon-a5d3ff?style=flat-square&labelColor=0b0d12)
![Swift 6](https://img.shields.io/badge/Swift-6-a5d3ff?style=flat-square&labelColor=0b0d12)
[![MIT license](https://img.shields.io/badge/license-MIT-a5d3ff?style=flat-square&labelColor=0b0d12)](LICENSE)

[Install](#install) · [Features](#features) · [Updates](#updates) · [Privacy](#privacy) · [Build it yourself](#build-it-yourself)

</div>

![Three sysbox panels with different looks on a desktop](docs/hero.jpg)

## Features

- **Eleven kinds of stats:** CPU, GPU, memory, temperature, battery, device batteries, network,
  storage, power, system and top processes, with small history graphs
- **Build your own panel:** drag parts in, around and out, with undo
- **Make it look like yours:** thirteen themes, or your own colors, fonts, bars,
  graphs, outline and background
- **Moves if you want:** an animation switch, off by default, brings some themes to life
- **One panel or many:** up to four columns, or a panel for each stat
- **Stays out of the way:** no Dock icon, shows on all Spaces, can be locked so
  that clicks pass through, snaps to edges, or floats on top
- **Light:** stops reading and drawing while windows cover it or the display is off
- **Honest:** a value that can't be read shows `n/a`, never a guess. No admin password needed.

### Themes

sysbox, receipt, gauge, neon, pixel, outline, blueprint, paper, terminal, ember, bare and
aurora. The thirteenth, glass, blurs what is behind it. Everything
that makes a theme special, such as torn paper, block bars or glow, is a setting that you can
mix with the rest. Save your own, or share them as small JSON files.

![Twelve themes side by side](docs/themes.jpg)

### Animation

Turn on "animate" in the menu or in "customize…":

- **aurora:** northern lights drift behind your stats. Picking it turns animation on, and picking another theme turns it off.
- **neon:** the glow breathes
- **outline:** the gap travels round the line
- **gauge:** bars sweep to each new value. The numbers never show anything that wasn't measured.
- **pixel** and **terminal:** a blinking cursor

You can also pick what moves in any other look. Animation is off until you turn it on. It runs at a low
frame rate, and stops while the panel is covered, the display sleeps or the screen is locked, in Low Power
Mode, and when Reduce Motion is on in the system settings.

What animation costs, measured on a MacBook Air M4, on battery, with one visible panel. Neon and outline were measured with version
1.1.2, the others with 1.1.1. Each was measured at least twice for 7 to 8 seconds:

| Theme | GPU use, still → animated | Power of the whole Mac |
| --- | --- | --- |
| aurora | 11% → 13% | no clear difference |
| gauge | 11% → 12% | no clear difference |
| pixel, terminal | 11% → 11% | no clear difference |
| neon | 11% → 13% | no clear difference |
| outline | 13% → 12% | no clear difference |
| outline with glow | 13% → 15% | no clear difference |

Without a panel, the GPU was at 10 to 11% and the Mac used about 6 W. "No clear difference" means less than what the same measurement
varied by itself, a few tenths of a watt. Up to version 1.1.1, animated outline took about 2 W more, so update if you use it.

### Layouts

Separate panels always keep a gap, also when a theme, larger text or more rows change their size. Your own places
are kept, so going back to the old look puts every panel back. If there is really no room left on the screen,
some panels overlap, but none leaves the screen. With snapping off you can also overlap them on purpose, which stays
until one of them changes its size.

![A wide bar, a separate panel for each stat, and a compact panel](docs/layouts.jpg)

### Customize

Choose "customize…" in the menu bar icon's menu. Changes show on the desktop right away.

<img src="docs/customize.jpg" width="700" alt="The customize window with the look settings and a live preview">

<sub>The pictures show the app's real interface with sample readings, on a made-up wallpaper.</sub>

## Install

You need macOS 15 or later and a Mac with Apple silicon.

1. Download `sysbox-….zip` from the [latest release](https://github.com/mo0n2k/sysbox/releases/latest)
   and open it to unpack the app.
2. **Drag sysbox to your Applications folder before you open it.** While it runs from
   Downloads, macOS doesn't let it update itself. If you forget, sysbox offers to copy itself there.
3. Open it. macOS says it can't check the app, because sysbox isn't notarized: that needs a
   paid Apple developer account. Click **Done**.
4. Open **System Settings › Privacy & Security**, scroll down to the message about
   sysbox and click **Open Anyway**. Confirm with your password or Touch ID.

You do this once. sysbox then shows up on the desktop and in the menu bar. To
start it with your Mac, choose "launch at login" in its menu.

To check the download, compare `shasum -a 256 sysbox-….zip` with the `.sha256` file next to it.

## Updates

sysbox looks for a new version about once a day. When there is one, its menu shows it, with what
is new, and installs it when you say so. Your settings stay. You can also choose
"updates › check for updates…", or turn the daily check off there.

Every update must be signed with sysbox's own key, or it isn't installed.

## Privacy

Everything sysbox reads stays on your Mac. There are no accounts, no analytics and no ads.
The only thing it connects to is GitHub, for updates: that request holds the
app's version and, like any download, comes from your IP address. Turn
off the daily check and it connects only when you ask.

It reads usage counters, sensors, battery data, your built-in drive's free space and your
local IP address. If you turn them on, "devices" reads the batteries of your accessories,
"external drives" their names and space, and "top processes" the names of your own running processes.

## How accurate it is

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
- **Devices** shows the Mac's battery and those of accessories, from the list that macOS keeps.
  Apple doesn't document that list, so a macOS update could break it.
  - Tested with real devices: MacBook, AirPods and AirPods case.
  - **Not tested yet:** Apple Watch, mouse, keyboard and trackpad. They should appear if macOS lists them.
  - macOS doesn't say how old a level is, so a number may be old if the device is away.
  - sysbox looks every 30 seconds, and shows the kind of device, never its name.
- **Storage** is the Mac's built-in drive. Free space includes what macOS can
  clear when it needs room, as in Finder, and is checked once a minute.
- **External drives** are a part of "storage" that you add in "customize…". Each volume shows its
  name, used and free space, and comes and goes as you plug it in and eject it.
  - Space is checked once a minute without opening or reading anything on the drive, so you can
    still eject it and a hard disk can sleep.
  - Free space includes what macOS can clear, where the format has that (APFS). Others, such as
    exFAT, show plain free space.
  - Tested with one external USB SSD (APFS). **Not tested yet:** hard disks, memory cards, and really
    unplugging a drive while sysbox shows it.
  - Volumes on one APFS drive share its space, so each shows the same free space.
  - Disk images, network drives and hidden volumes are left out. "Read" and "write" are for the
    built-in drive only.
- **Top processes** leaves out the system's processes, because macOS only shows
  those to an administrator. 100% is one CPU core, as in Activity Monitor. The
  list is an average over about 5 seconds, or the refresh time if that is longer.

Developed and checked on an M4. Other Apple silicon chips may show `n/a` for
clock speeds or temperatures.

## Build it yourself

You need Apple's Command Line Tools (`xcode-select --install`), not the full Xcode.

```bash
git clone https://github.com/mo0n2k/sysbox.git
cd sysbox
scripts/build-app.sh
open .build/sysbox.app
```

Run the tests with `scripts/test.sh`.

### Add a module

1. Make a folder in `Sources/sysbox/Modules/` with a reader (collects data) and a
   module class that implements `StatModule` and lists the parts it shows.
2. Add the module to the list in `Sources/sysbox/Core/ModuleRegistry.swift`.

The menu, the customize window and the refresh timer pick it up from there.
[AGENTS.md](AGENTS.md) has the details; `Modules/RAM` is a good example to copy.
What comes next is in the [roadmap](ROADMAP.md).

## Credits

- [macmon](https://github.com/vladkens/macmon) and [Stats](https://github.com/exelban/stats)
  worked out how to read clock speeds and sensors on Apple silicon
- [Sparkle](https://sparkle-project.org) does the updates
- [Conky](https://github.com/brndnmtthws/conky) is where the idea comes from

Licenses are in [THIRD_PARTY.md](THIRD_PARTY.md). sysbox is not related to the Sysbox container runtime.

## License

[MIT](LICENSE)
