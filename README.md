# ✨ Solstice for Mac (v1.1.4 — Winter Edition)

A lightweight, free, native macOS seasonal atmosphere overlay written in Objective-C (`Cocoa` + `Metal` + `CoreGraphics` + `AVFoundation`). Starting with **Winter Edition**: enjoy hardware-accelerated falling snow across all displays, opaque wind-sculpted snowdrifts on open windows and the Dock, a Polar Express-style winter snowplow train with cozy lit carriages (which your desktop cat can hop onto and ride!), Santa's sleigh with 4 galloping reindeer sweeping snow off the Dock, elastic string lights, a wind-swaying Christmas tree, a snow-free floating **Winter Mini-Games** window, independent ambient music & zero-echo procedural sound effects, and Smart Pause for fullscreen apps & Low Power Mode — all in a Universal binary with zero external dependencies.

---

## ✨ Features (v1.1.4 — Winter)

- **⚡ Metal GPU Snow, Fullscreen Snow-Only & Smart Pause** — instanced GPU particle rendering (`CAMetalLayer` with automatic CoreGraphics fallback), `CADisplayLink` vsync pacing with `NSTimer` watchdog, split static/dynamic dirty-rect layers, adaptive external-monitor FPS, smooth fade-in/out on pause, **Fullscreen Snow-Only mode** (only falling snowflakes render over fullscreen apps — zero drifts, cat, tree, lights, or scene interactions), accurate live Dock detection without phantom drifts, and optional **Smart Pause** for fullscreen apps & macOS **Low Power Mode**. Right-click (or `⌥ + Click`) the menu bar **❄️** icon for instant pause/resume. Requires **no Screen Recording or Accessibility permissions**.
- **🚂 Winter Snowplow Express & Santa's Sleigh** — clicking **🚂 Snow Express** shakes upper-window snow downward, flies **Santa's sleigh with 4 galloping reindeer (led by Rudolph) & twinkling garland** over the Dock with billowing frost-mist gusts, and rolls a classic **Polar Express steam snowplow train** (charcoal iron, deep burgundy & warm lit passenger carriages) along the bottom of the screen!
- **🐆 Expressive Silver Bengal Desktop Cat** — always walks and sleeps on top of the Dock & open windows, leaves fading **paw prints in snowdrifts**, **hops onto the snowy roof of the Polar Express** to ride across the screen (`All aboard! 🚂🐾`) or leaps over the locomotive, gets blown off the Dock by Santa's sleigh, swirls up in Snow Tornadoes, catches & carries fish treats in its mouth, purrs when stroked, and can be picked up & dragged onto any window.
- **🎮 Floating Winter Mini-Games (`Games` tab)** — a snow-free frosted-glass window with **keyboard (`← →` / `A D`) + `Space` Pause**, a header **🔊 / 🔇 SFX toggle**, persistent **🏆 Best Scores**, and 0% idle CPU:
  - **❄️ Tic-Tac-Toe (`❄️ vs 🐾`)** — Easy Cat, Smart Cat (minimax AI), or 2 Players with live cat reactions.
  - **🃏 Winter Memory** — 4×3 cozy winter pairs card game.
  - **🐟 Catch the Fish (Cat House Arena)** — twinkling snowy cat houses, catch jump, `+5s` clocks, `★` shields, and final 7-second **Fish Frenzy ×2!**
  - **🧱 Snowball Breaker** — winter Arkanoid with 4 themed levels (Classic Wall, 🎄 Christmas Tree, ❄️ Snowflake Diamond, 🏰 Ice Fortress), 2-HP crystals, snowball trails, 🔥 Fireball pierce, 🐢 Slow-Mo, ↔ Wide Paddle, ×2 Multi-Ball, and combo chimes.
- **🔊 Separate Ambient Music & Dry Action SFX (`AVAudioEngine`)** — zero MP3 files: spacious reverberated **🔥 Hearth**, **🌌 Cosmic**, and **🎵 Chimes** ambient soundscapes controlled independently from **zero-echo dry Action SFX** (natural cat meow & purr, Polar Express brass whistle & rail clack, Santa's sleigh jingle bells, tornado whoosh, and mini-game chimes) — both default to Off and pause cleanly to 0% CPU when idle.
- **🌪️ Unified `<SceneInteractiveEntity>` Force Physics & Wind-Swaying Tree** — Tornadoes, Santa's Sleigh gusts, and the Snow Express uniformly affect all scene objects (cat, snowmen, fish treats, and Labs characters), while the Christmas tree gently sways in the winter wind.
- **💡 Elastic Interactive String Lights** — dedicated **`✋ Stretch / Hang`** mode, 5 layouts, 6 blink styles, 8 color palettes + custom color picker, and full speed/glow/size/droop sliders.
- **🎨 Native macOS App Icon & Polished Menu** — custom `Solstice.icns` icon, persisted active Theme Preset (defaults to **Focus** with Silver Bengal cat), human-readable snowfall levels, disabled controls when paused, and hidden **`🧪 Labs`** in the footer.

---

## 🎛️ Menu Bar Controls

Click the **❄️** icon in the macOS menu bar *(Right-click or `⌥ + Click` to quickly Pause / Resume)*:

- **Main**: Master kill-switch (with smooth fade & version badge), persisted Theme Presets (`Focus`, `Cozy`, `Aurora`, `Blizzard`), independent **Ambient Music** (`Off`, `🔥 Hearth`, `🌌 Cosmic`, `🎵 Chimes` + Volume) and **`🔊 Action SFX`** toggle, Quick Actions (`🚂 Snow Express`, `🌪️ Tornado`, `🌨️ Snowfall`, `↩️ Reset`), plus a 4-way quick toggle row (`❄️ Snow`, `🐱 Cat`, `🎄 Tree`, `💡 Lights`).
- **Snow**: `❄️ Enable Snowfall`, Intensity (`Off / Light / Cozy / Heavy / Storm`), flake size, wind, max drift height, window/bottom drifts, cursor brush, corner frost, plus **Smart Pause** (`🎬 Pause in Fullscreen`, `🔋 Low Power Pause`).
- **Lights**: Garland layout presets, 6 blink styles, 8 color palettes + custom color picker, blink speed, brightness & glow, bulb size, droop/sag, plus **`✋ Stretch / Hang`** and **`↩️ Reset Lights`**.
- **Cat**: Toggle Silver Bengal cat, winter accessories (`No Hat`, `🎅 Santa`, `🧶 Beanie` + fluttering scarves), behavior (`Auto`, `Follow`, `Bottom`, `Sleep`), **Laser Pointer**, and **Drop Treat**.
- **Games**: Launch floating **❄️ Tic-Tac-Toe**, **🃏 Winter Memory**, **🐟 Catch the Fish**, and **🧱 Snowball Breaker**, or full-screen **🎯 Snowball Fight** & **⛄️ Snowman Mode**, plus **🏆 Best Scores**.
- **Footer**: `Launch at Login`, `🧪 Labs`, and `Quit`.

*(Press `Esc` or right-click at any time to exit Snowman Builder, Snowball Fight, or Stretch / Hang Lights mode.)*

---

## 📦 Download & Install (macOS 13+)

Works natively on **Apple Silicon (M1 / M2 / M3 / M4)** and **Intel Macs** (Universal Binary).

1. Download **`Solstice-macOS-universal.zip`** from the [v1.1.4 Release Page](https://github.com/DmitryLitvinenko/Solstice/releases/tag/v1.1.4).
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

### Test, Compile & Package
```bash
git clone https://github.com/DmitryLitvinenko/Solstice.git
cd Solstice
./test.sh
./build.sh
open build/Solstice.app
```

`test.sh` runs the native Objective-C TDD test suite (`tests/SolsticeTests.m`), and `build.sh` compiles a Universal Binary (`arm64` + `x86_64`), ad-hoc signs `build/Solstice.app`, and creates `build/Solstice-macOS-universal.zip`.
