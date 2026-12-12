# ✨ Solstice for Mac (v1.0.5 — Winter Edition)

A lightweight, free, native macOS seasonal atmosphere overlay written in Objective-C (`Cocoa` + `Metal` + `CoreGraphics` + `AVFoundation`). Starting with **Winter Edition**: enjoy hardware-accelerated falling snow across all displays, opaque wind-sculpted snowdrifts on open windows and the Dock, realistic fractured avalanche shake-off physics, elastic grab-and-stretch string lights with custom colors & blink modes, a realistic Christmas tree, an expressive Silver Bengal desktop cat you can pet, feed & carry onto windows, winter mini-games with glowing mode indicators, and built-in procedural ambient soundscapes — all in a ~340 KB Universal binary with zero external dependencies.

---

## ✨ Features (v1.0.5 — Winter)

- **⚡ Metal GPU Snow & ProMotion Sync** — instanced GPU particle rendering (`CAMetalLayer`) with smooth continuous rotation, `CADisplayLink` vsync pacing, split static/dynamic dirty-rect layers, adaptive FPS on passive external monitors, and true 0% idle GPU/CPU when snowfall is off (`No Snow`) or lights are `Steady`. Requires **no Screen Recording or Accessibility permissions**.
- **❄️ Realistic Snow & Multi-Shape Avalanche Physics** — 3 ambient flake types (6-pointed rotating crystals, fluffy tufts, soft bokeh) plus 6 distinct irregular broken-snow slab/chunk shapes that peel off shaken windows, cascade onto lower windows & the screen bottom, and shatter into splinters on impact.
- **🏔️ Opaque Window & Dock Drifts** — solid, non-translucent snow settles on visible top edges of open windows (occlusion-aware), the macOS Dock, and the screen bottom using multi-octave noise profiles so drifts stay naturally varied instead of flattening.
- **💡 Elastic Interactive String Lights** — grab any garland right on your desktop (or in **`✋ Stretch / Hang`** mode) and pull it down to stretch with realistic spring bounce! Choose from 5 layouts (`Top`, `Windows`, `Both`, `Frame`, `Off`), **6 blink styles** (`Twinkle`, `Wave`, `Chase`, `Pulse`, `Sparkle`, `Steady`), **8 color palettes** (`Classic`, `Warm Gold`, `Ice Blue`, `Candy`, `Aurora`, `Sunset`, `Neon`, plus a **Custom** color picker), adjustable **Blink Speed**, **Brightness & Glow**, **Bulb Size**, and **Droop**.
- **🎄 Realistic Christmas Tree & Frost** — multi-layered pine tree with warm glow, ornaments, and twinkling lights, plus subtle corner frost that melts under your cursor.
- **🐆 Expressive Desktop Cat (Silver Bengal default)** — always walks and sleeps on top of the Dock & open windows (even in Focus, Sleep, or No Snow mode), leaps to **catch dropped fish treats and proudly carries them in its mouth** before eating, curls up to sleep (`z Z z`), stretches, grooms, shakes off snow, bats at low-hanging garland bulbs, tracks your cursor with live emerald eyes, purrs with `^ ^` happy eyes & floating hearts when stroked, and can be **picked up & dragged** onto any window! Includes 5 coats, side-by-side Hat & Scarf pickers, **Laser Pointer**, and **Fish Treats**.
- **🚜 Interactive Winter Play & Mode HUD** — dispatch detailed **Snowplow Trucks** (`1.0x–2.0x` depth-scaling blades), build multiple snowmen seamlessly in persistent **Snowman Mode**, play **Snowball Fight**, or unleash a **Snow Tornado** — all interactive modes feature a glowing screen-edge border and top HUD banner with a clickable **`✕ Done`** button.
- **🎵 Built-in Procedural Soundscapes (`AVAudioEngine`)** — zero MP3 files: real-time synthesized **🔥 Hearth** (crackling wood fireplace + soft winter wind), **🌌 Cosmic** (deep-space ambient pads + celestial chimes), and **🎵 Chimes** (gentle winter music box), with smooth volume control and 0% CPU when `Off` (or when the master switch is turned off).
- **🧪 Hidden Experimental Labs** — tucked away in the menu footer (`🧪 Labs`) for extra chaotic toys (`🎲 Random Surprise`, `💥 Snow Explosion`, and experimental characters).

---

## 🎛️ Menu Bar Controls

Click the **❄️** icon in the macOS menu bar:

- **Main**: Master kill-switch, curated Theme Presets (`Focus`, `Cozy`, `Aurora`, `Blizzard`), Ambient Soundscape (`Off`, `🔥 Hearth`, `🌌 Cosmic`, `🎵 Chimes` + Volume), quick play & actions (`🚜 Plow Snow`, `⛄️ Snowman`, `🎯 Snowballs`, `🌪️ Tornado`, `🌬️ Shake All`, `↩️ Reset`), plus a 4-way quick toggle row (`❄️ Snow`, `🐱 Cat`, `🎄 Tree`, `💡 Lights`).
- **Snow**: Intensity (`0–1000`), flake size, wind, max drift height (up to `140px`), window/bottom drifts, cursor brush, and corner frost.
- **Lights**: Garland layout presets, 6 blink styles, 8 color palettes + custom color picker, blink speed, brightness & glow, bulb size, droop/sag, plus **`✋ Stretch / Hang`** and **`↩️ Reset Lights`**.
- **Cat**: Toggle cat, coat (`Bengal` default, `Ginger`, `Tuxedo`, `Snow`, `Gray`), winter hat (`No Hat`, `🎅 Santa`, `🧶 Beanie`), fluttering scarf, behavior (`Auto`, `Follow`, `Bottom`, `Sleep`), **Laser Pointer**, and **Drop Treat**.
- **Footer**: `Launch at Login`, `🧪 Labs`, and `Quit`.

*(Press `Esc` or right-click at any time to exit Snowman Builder, Snowball Fight, or Stretch / Hang Lights mode.)*

---

## 📦 Download & Install (macOS 13+)

Works natively on **Apple Silicon (M1 / M2 / M3 / M4)** and **Intel Macs** (Universal Binary).

1. Download **`Solstice-macOS-universal.zip`** from the [v1.0.5 Release Page](https://github.com/DmitryLitvinenko/Solstice/releases/tag/v1.0.5).
2. Double-click the `.zip` file to unpack **`Solstice.app`**.
3. Drag **`Solstice.app`** into your **`/Applications`** folder.
4. Launch **`Solstice.app`** — a **❄️** icon will appear in your top menu bar.

### First Launch Note (macOS Gatekeeper)

Because Solstice is free, open-source, and ad-hoc signed (without a paid Apple Developer certificate), macOS may show a warning on the first launch after downloading:

- **Option A (No Terminal):** Try opening `Solstice.app` once, then open **System Settings → Privacy & Security**, scroll to the bottom, and click **Open Anyway**.
- **Option B (Terminal — 1 command):**
  ```bash
  xattr -cr /Applications/Solstice.app
  ```
  After that, `Solstice.app` opens normally with a double-click.

---

## 🛠️ Build from Source

### Requirements
- macOS 13.0 or later
- Xcode Command Line Tools (`xcode-select --install`) — no full Xcode required

### Compile & Package
```bash
git clone https://github.com/DmitryLitvinenko/Solstice.git
cd Solstice
chmod +x build.sh
./build.sh
open build/Solstice.app
```

`build.sh` compiles a Universal Binary (`arm64` + `x86_64`), ad-hoc signs `build/Solstice.app`, and creates `build/Solstice-macOS-universal.zip`.
