# ✨ Solstice for Mac (v1.1.0 — Winter Edition)

A lightweight, free, native macOS seasonal atmosphere overlay written in Objective-C (`Cocoa` + `Metal` + `CoreGraphics` + `AVFoundation`). Starting with **Winter Edition**: enjoy hardware-accelerated falling snow across all displays, opaque wind-sculpted snowdrifts on open windows and the Dock, realistic fractured avalanche shake-off physics, elastic string lights, Santa's sleigh with 4 galloping reindeer sweeping snow off the Dock, an expressive Silver Bengal desktop cat that leaps over snowplows and swirls in tornadoes, a snow-free floating **Winter Mini-Games** window (Tic-Tac-Toe, Winter Memory, Catch the Fish Cat House Arena, and Snowball Breaker), and built-in procedural ambient soundscapes — all in a ~380 KB Universal binary with zero external dependencies.

---

## ✨ Features (v1.1.0 — Winter)

- **⚡ Metal GPU Snow & ProMotion Sync** — instanced GPU particle rendering (`CAMetalLayer`) with smooth continuous rotation, `CADisplayLink` vsync pacing, split static/dynamic dirty-rect layers, adaptive FPS on passive external monitors, and true 0% idle GPU/CPU when snowfall is off or mini-games are idle. Requires **no Screen Recording or Accessibility permissions**.
- **🎮 Floating Winter Mini-Games (`Games` tab)** — a dedicated snow-free frosted-glass window floating above the snowfall without blocking your other apps, with persistent **🏆 Best Scores** and 0% idle CPU:
  - **❄️ Tic-Tac-Toe (`❄️ vs 🐾`)** — play against Easy Cat, Smart Cat (minimax AI), or 2 Players, with live desktop cat reactions.
  - **🃏 Winter Memory** — 4×3 cozy winter pairs card game.
  - **🐟 Catch the Fish (Cat House Arena)** — run your Silver Bengal between twinkling snowy cat houses to catch silver/gold fish, dodge snowballs, grab `+5s` clocks & `★` shields, and survive the final 7-second **Fish Frenzy ×2!**
  - **🧱 Snowball Breaker** — winter Arkanoid with 4 themed levels (Classic Wall, 🎄 Christmas Tree, ❄️ Snowflake Diamond, 🏰 Ice Fortress), frosted 2-HP crystal bricks, snowball trails, power-ups (`↔` Wide Paddle, `×2` Multi-Ball, `🔥` Fireball Pierce, `🐢` Slow-Mo, `♥` Extra Life), and procedural combo chimes.
- **🎅 Santa's Sleigh, Reindeer & Bottom Snowplow** — clicking **🚜 Plow Snow** shakes snow off all upper windows straight down to the Dock & bottom, sends **Santa's sleigh with a 4-reindeer team (led by Rudolph) and twinkling garland** swooping over the Dock to blow snow off with billowing frost-mist wind, and dispatches a **Snowplow Truck** along the bottom of the screen!
- **🐆 Expressive Silver Bengal Desktop Cat** — always walks and sleeps on top of the Dock & open windows, leaps cleanly over approaching snowplows (`Hop! 🚜`), gets blown off the Dock by Santa's sleigh breeze (`Whoa! 💨🎅`), swirls up in the Snow Tornado (`Wheee! 🌪️`), catches & carries fish treats in its mouth, purrs with `^ ^` eyes when stroked, and can be picked up & dragged onto any window.
- **🌪️ Unified Environmental Force Physics (`<SceneInteractiveEntity>`)** — Tornadoes, Santa's Sleigh gusts, and Snowplows affect all scene entities uniformly (cat, snowmen, fish treats, and experimental characters).
- **❄️ Realistic Snow & Opaque Window/Dock Drifts** — 3 ambient flake types plus 6 irregular broken-snow slab shapes, with **Window Drifts** enabled by default and smooth post-tornado snowfall recovery.
- **💡 Elastic Interactive String Lights** — dedicated **`✋ Stretch / Hang`** mode (never conflicts with dragging windows!), 5 layouts, 6 blink styles, 8 color palettes + custom color picker, and full speed/glow/size/droop sliders.
- **🎵 Built-in Procedural Soundscapes (`AVAudioEngine`)** — zero MP3 files: **🔥 Hearth**, **🌌 Cosmic**, and **🎵 Chimes**, plus gentle procedural game chimes and cat purr/meow (strictly silent when `Off`).
- **🧪 Hidden Experimental Labs** — tucked away in the footer (`🧪 Labs`) for extra toys (`🎲 Random Surprise`, `💥 Snow Explosion`, and experimental characters).

---

## 🎛️ Menu Bar Controls

Click the **❄️** icon in the macOS menu bar:

- **Main**: Master kill-switch (dims tabs when paused), active-highlighted Theme Presets (`Focus`, `Cozy`, `Aurora`, `Blizzard`), Ambient Soundscape (`Off`, `🔥 Hearth`, `🌌 Cosmic`, `🎵 Chimes` + Volume), Quick Actions (`🚜 Plow Snow`, `🌪️ Tornado`, `🌨️ Snowfall`, `↩️ Reset`), plus a 4-way quick toggle row (`❄️ Snow`, `🐱 Cat`, `🎄 Tree`, `💡 Lights`).
- **Snow**: `❄️ Enable Snowfall` toggle, Intensity (`0–1000`), flake size, wind, max drift height, window/bottom drifts, cursor brush, and corner frost.
- **Lights**: Garland layout presets, 6 blink styles, 8 color palettes + custom color picker, blink speed, brightness & glow, bulb size, droop/sag, plus **`✋ Stretch / Hang`** and **`↩️ Reset Lights`**.
- **Cat**: Toggle Silver Bengal cat, winter accessories (`No Hat`, `🎅 Santa`, `🧶 Beanie` + fluttering scarves), behavior (`Auto`, `Follow`, `Bottom`, `Sleep`), **Laser Pointer**, and **Drop Treat**.
- **Games**: Launch floating **❄️ Tic-Tac-Toe**, **🃏 Winter Memory**, **🐟 Catch the Fish**, and **🧱 Snowball Breaker**, or full-screen **🎯 Snowball Fight** & **⛄️ Snowman Mode**, plus **🏆 Best Scores**.
- **Footer**: `Launch at Login`, `🧪 Labs`, and `Quit`.

*(Press `Esc` or right-click at any time to exit Snowman Builder, Snowball Fight, or Stretch / Hang Lights mode.)*

---

## 📦 Download & Install (macOS 13+)

Works natively on **Apple Silicon (M1 / M2 / M3 / M4)** and **Intel Macs** (Universal Binary).

1. Download **`Solstice-macOS-universal.zip`** from the [v1.1.0 Release Page](https://github.com/DmitryLitvinenko/Solstice/releases/tag/v1.1.0).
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
