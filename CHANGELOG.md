# Changes

## 1.1.2

- **Much lighter animations.** Measured on a MacBook Air M4 on battery, animated outline used about 2 W more than still outline.
  Now there is no clear difference. GPU use went from 56% to 12%, with glow from 62% to 15%, and in animated neon from 25% to 13%.
- Outline also takes less work to draw when nothing moves: GPU use went from 24% to 13%.
- Why: macOS had to blur every shadow and glow again for each frame, in outline 65 of them. Now they are kept as a
  picture while something moves.
- They look the same as before.

## 1.1.1

- Fixed: separate panels could touch or overlap after switching to a theme with taller or wider panels. They now
  always keep their gap, also with larger text, more rows or another screen. Going back to the old theme puts every panel
  back where you had it.
- If panels were touching after an earlier theme change, updating spaces them out again, as long as snapping is on.
  With snapping off they stay as they are until a panel changes its size, because you may want them that way.
- Picking a theme now also sets its animation: on for aurora, off for all others. You can still turn "animate" on for any
  theme afterwards, and a look you save remembers it. Before, animation stayed on after leaving aurora.

## 1.1.0

- **Animated themes:** turn on "animate" in the menu or in "customize…". The glow of neon breathes, the gap
  in outline travels round the line, gauge's bars sweep, and pixel and terminal get a blinking cursor.
  It's off until you turn it on, so this update changes nothing by itself.
- New theme, **aurora:** northern lights that drift behind your stats. Picking it turns animation on.
- Animation stops while the panel is covered, the display sleeps or the screen is locked, in Low Power Mode, and
  with Reduce Motion.
- Good to know: this was released before its graphics and battery cost was measured on a visible desktop. The results are in
  the README: outline is heavy when animated, neon a little, the others are not.

## 1.0.4

- **External drives** in "storage": the name, used and free space of each drive that is plugged in, with a bar.
  To show them, open "customize…" and drag "up to 2 external drives" (or 4) from the parts to your panel.
- They come and go as you plug drives in and eject them, and don't keep a drive busy or awake.
- Good to know: this is tested with one external USB SSD (APFS). Hard disks, memory cards and really
  unplugging a drive while sysbox shows it are **not tested yet**. Formats other than APFS show plain free space.

## 1.0.3

- New stat, **devices:** the batteries of your MacBook, AirPods, their case and other accessories that
  macOS lists, each with a bar and a charging mark. It's off until you turn it on in the menu
  or in "customize…".
- Good to know about "devices":
  - It is tested with a MacBook, AirPods and their case. Apple Watch, mouse, keyboard and trackpad
    are **not tested with real devices yet**. They should appear if macOS lists them.
  - The list of batteries is undocumented by Apple, so a macOS update could break it.
  - macOS doesn't say how old a level is, so a number may be old if the device is away.

## 1.0.2

- Fixed: glow and hard shadow made panels larger and moved them. They now stay exactly where
  they are, and clicks next to a glowing panel reach the desktop.

## 1.0.1

- Four new themes:
  - **receipt:** a paper receipt with dotted lines and a torn edge
  - **gauge:** an instrument panel with amber segments that turn red at the top
  - **neon:** a glowing sign in pink and cyan
  - **pixel:** an old game screen made of blocks
- New look settings to mix with any theme: bar and graph styles, bar size and color, red above 80%,
  pixel corners, torn edge, glow, hard shadow, outline color, dots in rows, and lines between stats

## 1.0.0

The first release.

- A live panel on the desktop: CPU, GPU, memory, temperature, battery, network,
  storage, power, system and top processes
- Customize window with drag and drop, eight themes, your own themes, and layouts
- One panel, or a panel for each stat
- Launch at login, and updates inside the app
