<div align="center">

<h1>TuneDrop</h1>

<p><strong>A Tactile Desktop Vinyl Player &amp; Lossless Audio Studio for macOS &amp; Windows</strong></p>

<p>
  <a href="./README_ZH.md">简体中文</a> ·
  <a href="#download">Download v3.0.0</a> ·
  <a href="#features">Features</a> ·
  <a href="#build-from-source">Build from Source</a>
</p>

<p>
  <img src="https://img.shields.io/badge/Version-3.0.0-18181b?style=flat-square" alt="Version 3.0.0" />
  <img src="https://img.shields.io/badge/macOS-Universal%20(M1--M4%20%2B%20Intel)-18181b?style=flat-square&logo=apple" alt="macOS Universal" />
  <img src="https://img.shields.io/badge/Windows-64--bit-18181b?style=flat-square&logo=windows" alt="Windows 64-bit" />
  <img src="https://img.shields.io/badge/Languages-English%20%7C%20%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-18181b?style=flat-square" alt="Bilingual" />
  <img src="https://img.shields.io/badge/License-MIT-2bc663?style=flat-square" alt="MIT License" />
</p>

<br />

<img src="./assets/hero-en.jpg" alt="TuneDrop Desktop Vinyl Player & Audio Studio" width="560" />

</div>

---

## Why TuneDrop?

TuneDrop brings the tactile ritual of a Dieter Rams / Technics audiophile turntable to your desktop — combined with a fast, offline-first local lossless library, interactive synced lyrics, and a precision audio trim & ringtone studio.

No clutter, no ads, no Python or Homebrew setup required in prebuilt releases.

<div align="center">
  <table>
    <tr>
      <td align="center" width="50%">
        <img src="./assets/lyrics-vu-en.jpg" alt="Synced Lyrics & Live VU Meter" width="100%" />
      </td>
      <td align="center" width="50%">
        <img src="./assets/trim-ringtone-en.jpg" alt="Audio Trim & iPhone Ringtone Studio" width="100%" />
      </td>
    </tr>
  </table>
</div>

---

## Features

- **Tactile Audiophile Turntable UI**
  - Brushed-aluminum light & obsidian-dark themes with a 3-row Technics strobe platter, micro-grooves, sweeping sheen, spinning embedded album artwork, S-curved chrome tonearm synced to playback & trim position, warm amber stylus glow, and a transparent smoked-crystal live analog dB VU meter.
- **Offline-First Local Lossless Music Library**
  - Drag & drop or import local `MP3`, `M4A`, `FLAC`, `WAV`, `M4R`, `AAC`, `OGG`, `OPUS`, or entire folders.
  - Automatic offline embedded album cover extraction + Repeat All / Repeat One / Shuffle playback modes.
- **Frameless Synced Lyrics & Sidecar `.lrc`**
  - Large floating synced lyrics printed directly onto the deck — click any lyric line to seek and sweep the tonearm in real time.
  - Supports local sidecar `.lrc` files and optional automatic `.lrc` export alongside audio tracks.
- **Multi-Source Search, Instant Preview & Precision Trim Studio**
  - Search and audition audio streams directly on the turntable (`YouTube`, `Bilibili`, `SoundCloud`), or paste/drop URLs for single tracks, playlists, and batch queues.
  - Interactive dual-handle groove trim slider, optional **1.5s smooth Fade In / Fade Out**, and one-click export to **MP3, M4A, FLAC, WAV, iPhone `.m4r` Ringtone (auto-capped ≤ 40s), and MP4**.
- **Built-In Fast Engine & Zero-Maintenance Tooling**
  - Prebuilt releases bundle pre-extracted high-speed `yt-dlp` (onedir), static `FFmpeg`, and `FFprobe`.
  - One-click in-app **Update Engine**, **Browser Cookies** selection, automatic system proxy detection, and **instant English / 简体中文 live language switching** (auto-follows OS language by default).

---

## Download

Grab the latest prebuilt installers from **[GitHub Releases](../../releases/latest)** — zero dependencies needed:

| Platform | Architecture | Package |
| --- | --- | --- |
| **macOS** (14.0+) | Apple Silicon (M1–M4) & Intel Universal2 | `TuneDrop-3.0.0-Universal.dmg` |
| **Windows** (10 / 11) | x64 Installer (Recommended) | `TuneDrop-3.0.0-Setup.exe` |
| **Windows** (10 / 11) | x64 Portable (No Install) | `TuneDrop-3.0.0-Portable.exe` |

> **macOS First-Launch Note:** Since prebuilt releases are ad-hoc signed without a paid Apple Developer notarization certificate, macOS Gatekeeper may show *"TuneDrop is damaged"* or *"unverified developer"* after downloading from the internet. After dragging `TuneDrop.app` into `/Applications`, run:
> ```bash
> xattr -cr /Applications/TuneDrop.app
> ```
> (Or right-click → Open `Mac-First-Launch-Fix.command` from the Release assets.)

---

## Project Structure

```text
TuneDrop/
├── macos/                  # Native SwiftUI + AppKit + AVFoundation app (Universal2)
│   ├── Package.swift
│   ├── Sources/TuneDrop/
│   └── Scripts/            # App icon generator, build_app.sh, Gatekeeper fix script
├── windows/                # Electron 34 + React 18 + TypeScript + Vite desktop app
│   ├── electron/           # Main process, IPC, media protocol, services
│   ├── shared/             # Shared TypeScript models & formatting utilities
│   ├── src/                # React components, Canvas turntable, live Web Audio VU meter
│   └── scripts/            # esbuild & pure-JS Windows PE resedit icon patcher
└── assets/                 # Promo graphics & README visuals
```

---

## Build from Source

### macOS (Native SwiftUI)

Requires Xcode / Swift 5.10+ on macOS 14+:

```bash
cd macos
# Optional: place Universal2 yt-dlp-dir/, static ffmpeg, and ffprobe into macos/Resources/bin/
# Or install yt-dlp & ffmpeg via Homebrew for local development:
brew install yt-dlp ffmpeg

# Build Universal2 .app, install to /Applications, and package .dmg:
bash Scripts/build_app.sh --universal --install --dmg
```

### Windows (Electron + React + TypeScript)

Requires Node.js 20+:

```bash
cd windows
npm install

# Run in development mode
npm run dev

# Build Windows x64 Setup & Portable installers (works on both Windows & macOS!)
# Optional: place yt-dlp.exe (+ _internal/), ffmpeg.exe, ffprobe.exe & DLLs in windows/resources/bin/win/
npm run pack:win
```

---

## Third-Party Acknowledgments & Disclaimer

- Powered by open-source tools [yt-dlp](https://github.com/yt-dlp/yt-dlp) and [FFmpeg](https://ffmpeg.org/).
- TuneDrop is an independent local desktop audio player and media processing utility intended strictly for personal library management, educational archiving, and authorized audio editing. Users are solely responsible for respecting copyright laws and third-party terms of service.

## License

Licensed under the [MIT License](./LICENSE).
