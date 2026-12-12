# ✨ Solstice for Mac (v1.0.0 — Winter Edition)

A lightweight, free, native macOS seasonal atmosphere overlay written in Objective-C (`Cocoa` + `CoreGraphics` + `AVFoundation`). Starting with **Winter Edition**: enjoy falling snow across all displays, organic wind-sculpted snowdrifts on open windows and the Dock, avalanche shake-off physics, interactive garlands, a realistic Christmas tree, a Dock-aware desktop cat, winter mini-games, and built-in procedural ambient soundscapes — all in a ~260 KB Universal binary with zero external dependencies.

---

## ✨ Features (v1.0.0 — Winter)

- **❄️ Falling Snow Overlay** — smooth 60 FPS transparent click-through overlay across single & multi-monitor setups. Requires **no Screen Recording or Accessibility permissions**.
- **🏔️ Organic Window & Dock Drifts** — snow settles on visible top edges of open windows (occlusion-aware), the macOS Dock, and the screen bottom using multi-octave noise profiles so drifts stay naturally varied instead of flattening.
- **🌬️ Avalanche Shake & Brush Physics** — shake or briskly move any window to send snow tumbling off with realistic powder & chunk aerodynamics, or sweep your cursor through drifts to brush snow away.
- **💡 Interactive String Lights** — choose from layout presets (`Top`, `Windows`, `Both`, `Frame`, `Off`), 4 animation styles (`Twinkle`, `Wave`, `Chase`, `Warm`), 4 color palettes (`Classic`, `Gold`, `Ice`, `Candy`), adjustable droop/sag, pendulum cursor sway, and custom **Hang Custom** garlands.
- **🎄 Realistic Christmas Tree & Frost** — multi-layered pine tree with warm glow, ornaments, and twinkling lights; subtle corner frost that melts under your cursor; and **Blizzard** window icicles you can snap off with a click.
- **🐱 Desktop Cat** — walks across the screen bottom, leaps onto the Dock and open windows, chases a **Laser Pointer**, runs for **Fish Treats**, and purrs/meows when petted or fed (when audio is on).
- **🚜 Interactive Winter Play** — dispatch detailed **Snowplow Trucks** (pushing a growing rolling snowball that hides cleanly behind overlapping front windows), **Roll a Snowman** with your cursor, play **Snowball Fight** (gradually crumbling snowmen + live score), or unleash a **Snow Tornado**.
- **🎵 Built-in Procedural Soundscapes (`AVAudioEngine`)** — zero MP3 files: real-time synthesized **🔥 Hearth** (crackling wood fireplace + soft winter wind), **🌌 Cosmic** (deep-space ambient pads + celestial chimes), and **🎵 Chimes** (gentle winter music box), with smooth volume control and 0% CPU when `Off`.
- **🧪 Hidden Experimental Labs** — tucked away in the menu footer (`🧪 Labs`) for extra chaotic toys (`🎲 Random Surprise`, `💥 Snow Explosion`, and experimental characters).

---

## 🎛️ Menu Bar Controls

Click the **❄️** icon in the macOS menu bar:

- **Main**: Theme presets (`Only Snow`, `Focus`, `Christmas`, `Blizzard`), Ambient Soundscape (`Off`, `🔥 Hearth`, `🌌 Cosmic`, `🎵 Chimes` + Volume), quick play & actions (`🚜 Plow Snow`, `⛄️ Snowman`, `🎯 Snowballs`, `🌪️ Tornado`, `🌬️ Shake All`, `↩️ Reset`), plus quick `🐱 Desktop Cat` and `🎄 Tree` toggles.
- **Snow**: Intensity (up to `1000`), flake size, wind, max drift height (up to `140px`), window/bottom drifts, cursor brush, icicles, and corner frost.
- **Lights**: Garland layout presets, animation styles, color palettes, droop/sag slider, Christmas tree toggle, and custom **Hang Custom** garlands.
- **Cat**: Toggle cat, coat color (`Ginger`, `Tuxedo`, `Snow`, `Gray`), scarf color, behavior (`Auto`, `Follow`, `Bottom`, `Sleep`), **Laser Pointer**, and **Drop Treat**.
- **Footer**: `Launch at Login`, `🧪 Labs`, and `Quit`.

*(Press `Esc` or right-click at any time to exit Snowman Builder, Snowball Fight, or Hang Lights mode.)*

---

## 📦 Download & Install (macOS 13+)

Works natively on **Apple Silicon (M1 / M2 / M3 / M4)** and **Intel Macs** (Universal Binary).

1. Download **`Solstice-macOS-universal.zip`** from the [v1.0.0 Release Page](https://github.com/DmitryLitvinenko/Solstice/releases/tag/v1.0.0).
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
