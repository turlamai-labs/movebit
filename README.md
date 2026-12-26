# MoveBit

> **0.1.0 — the platform-narrowed restart (2026-11-19).** MoveBit ships macOS + Windows only ([issue #169](https://github.com/turlamai-labs/movebit/issues/169)); the version line restarts at 0.1.0 and every pre-reset release is retired history with no migration path. For the latest published build, check Releases.

A desktop health reminder app: water, stand-up and eye-rest cues delivered by **Mubi（沐比）**, a small original character who offers an invitation beside its resting position and quietly keeps you company. Reminders are designed not to steal keyboard focus or block work; the transparent area outside the interactive companion and its controls stays click-through. One Racket domain core (the canonical reminder state machine) drives first-party native hosts on Windows and macOS over [Rivet](https://github.com/turlamai-labs/rivet)'s typed RPC.

[![release](https://img.shields.io/github/v/release/turlamai-labs/movebit)](https://github.com/turlamai-labs/movebit/releases/latest) ![platform](https://img.shields.io/badge/platform-macOS%20%7C%20Windows-lightgrey) ![built with](https://img.shields.io/badge/built%20with-Rivet-c15f3c) [![CI](https://github.com/turlamai-labs/movebit/actions/workflows/ci.yml/badge.svg)](https://github.com/turlamai-labs/movebit/actions/workflows/ci.yml) [![License](https://img.shields.io/badge/license-BUSL--1.1-blue)](LICENSE)

**English** · [中文](README.zh-CN.md)

## Start here

Current preview is free and source-available under BUSL-1.1 (each version converts to MIT on its change date). The current priority is Mubi's reminder reliability, accessibility, local data and native update quality; there is no Pro edition or paid gate planned for the development phase. Desktop previews for macOS and Windows; Linux desktop support was retired in the 0.1.0 restart (issue #169). Idle detection depends on the desktop session; when no reliable idle API is available, MoveBit falls back to elapsed time.

[Installation, first use, privacy, backup and recovery](docs/USER-GUIDE.md) · [简体中文](docs/USER-GUIDE.zh-CN.md)

## Why

Most reminder tools lose the moment the notification becomes easy to dismiss — or they overcorrect with a fullscreen takeover. MoveBit is designed around a stronger contract:

- **Track active work instead of blindly counting wall-clock time.** Session-wide idle detection is available on Windows and macOS. Otherwise MoveBit deliberately falls back to elapsed time instead of inventing idle data.
- **Offer a persistent invitation without taking over the screen.** Mubi waits beside its resting position. Use Done, partial completion, Later or Hide in the invitation or menu; petting Mubi is companionship only and never records completion.
- **Stay honest about what a click means.** Done is a self-report, never a measurement. Silence never counts as completion either: an unanswered invitation stays on screen, and a reminder firing while one is open merges into the same invitation (one Mubi, every meaning preserved) — nothing is settled behind your back. Focus mode queues cues and returns one bounded summary — never a pile-up.
- **Do not nag after a real break.** Being idle beyond the away threshold resets every reminder cycle when you return, and the break itself is never counted as active work.
- **Show patterns, not just today's number.** 7-day and 30-day activity history tracks continuous-work streaks, recent longest sessions, active-day averages, and the busiest recent day.
- **Ship native installers and portable archives for every supported desktop.** Windows gets an MSI plus a portable ZIP, and macOS gets a DMG plus a portable ZIP on both Apple silicon and Intel.

## Architecture

MoveBit is rebuilt on [Rivet](https://github.com/turlamai-labs/rivet): all policy lives in one Racket domain core (`app/backend.rkt` + `racket/`), and every platform host is a thin native shell that renders state and forwards user actions over typed RPC (RVT1):

| Host | Stack | Directory |
| --- | --- | --- |
| Windows | WinUI 3 (C++/WinRT), embedded Racket CS | `windows/` |
| macOS | SwiftUI | `macos-host/` |

The Racket runtime is statically linked into each host — no external interpreter, no .NET, no Electron. Config and history files, paths, and formats are identical across hosts (`%APPDATA%\movebit` on Windows, the platform application-data directory elsewhere), so an install upgrades in place.

## Features

- ⏱️ **Active-work monitoring** — Windows `GetLastInputInfo`, macOS CoreGraphics
- 🐹 **Mubi, the reminder character** — an attached invitation with clear advice and explicit actions, screen-reader labels and Reduce Motion support. Between reminders Mubi offers occasional quiet gestures. Petting never counts as Done.
- 💧 **Three independent cycles** — water, sit and eye rest on the one balanced cadence (50 / 60 / 20 active minutes); several due reminders merge into one cue with every meaning preserved
- ✅ **An honest cue lifecycle** — due → pending/displayed → acknowledged (self-reported) | snoozed; invitations persist until answered and never pile up — a new reminder merges into the open one
- 🎯 **Focus mode** — presentation silence that queues cues and returns one bounded summary; tray Done/Later/Hide stay reachable at all times
- 📊 **7 / 30-day history** — switchable activity chart backed by up to 370 days of persisted history
- 🧠 **Work-pattern insights** — current continuous session, today's/recent longest session, active-day average, busiest recent day
- 🌓 **中文 / English** — switched in app or resolved from the system UI language
- 🔁 **Autostart on login** — Windows registry / macOS LaunchAgent, owned by the backend
- ⏸️ **Pause for one hour** — with exact pause-expiry accounting
- 🔒 **Single-instance activation** — relaunching surfaces the existing instance instead of duplicating it
- 📦 **Native + portable distribution** — Windows MSI, macOS DMG, portable ZIPs

## Install

Grab your build from the [product page](https://movebit.jrtx.site/), which serves installers through `dl.jrtx.site` ([GitHub Releases](https://github.com/turlamai-labs/movebit/releases/latest) is the fallback and carries the release notes):

| Platform | Portable archive | Installer |
| --- | --- | --- |
| macOS Apple silicon | `movebit-<version>-macos-arm64.zip` | `movebit-<version>-macos-arm64.dmg` |
| macOS Intel | `movebit-<version>-macos-x64.zip` | `movebit-<version>-macos-x64.dmg` |
| Windows x64 | `movebit-<version>-windows-x64.zip` | `movebit-<version>-windows-x64.msi` |
| Windows ARM64 | runs the x64 build via Windows on ARM's x64 emulation | — |

Assets follow one lowercase scheme, `movebit-<version>-<os>-<arch>.<ext>` (for example `movebit-0.1.0-macos-arm64.dmg`). Release downloads include one checked `SHA256SUMS` file covering all versioned packages and the Ed25519-signed `update-manifest.json` for in-app updates. Per-file checksum sidecars and duplicate versionless installers are not published.

Platform notes:

- **Windows** — run the MSI for a normal installed app, or unpack the portable ZIP anywhere you like. On ARM64 Windows, use the x64 assets: Windows on ARM runs them through its x64 emulation, and no native ARM64 build is published.
- **macOS** — open the DMG and drag the app to Applications; the portable ZIP contains the app bundle. The stable release workflow requires Developer ID signing and notarization; development QA archives are ad-hoc signed and not notarized.

> Windows builds may lack publisher code signing and show SmartScreen warnings. Verify the release checksums and source; do not disable system-wide security protections.

## How it works

Three independent cycles advance on a 30-second scheduler tick, all on one balanced cadence that is the product's default and needs no studying:

- **Sit cycle** accumulates active work only. At 50 active minutes it becomes a cue — Mubi stands up and invites a stretch.
- **Water cycle** runs independently — every 60 active minutes Mubi raises a cup.
- **Eye-rest cycle** runs independently — every 20 active minutes Mubi closes its eyes and suggests looking far away.

Idle time at or above the away threshold (5 minutes) freezes accumulation. On return, all cycles restart from zero. Oversized clock jumps such as system sleep are clamped so stale reminders are not dumped after wake.

Each due tick merges into ONE cue that moves through an explicit lifecycle: `due → pending/displayed → acknowledged | snoozed`. Done is a self-report (never a measurement) — use an explicit Done action or confirm selected reminder kinds; Later defers every merged kind by 10 active minutes; Hide claims nothing. An unanswered invitation persists without claiming completion; a new due reminder merges into it. Focus, Pause and Hide can tuck it away. Focus mode queues cues silently and delivers one bounded summary when it ends.

Daily stats are flushed to the history store every few minutes, archived across day boundaries, and pruned to the most recent 370 days.

## Configuration

Settings and history live in the machine-local `movebit.sqlite3` database (`%APPDATA%\movebit` on Windows; the platform application-data directory on macOS). Optional cross-device sharing exchanges versioned device/day records through a separate folder; it never synchronizes the live database. See [storage and sync](docs/STORAGE.md) and the [backup guide](docs/USER-GUIDE.md#data-backup-and-recovery). The defaults are the product: there is no rhythm to study, no per-kind switches and no presentation options — the balanced cadence (50/60/20), one companion presentation and drag-to-place (plus Move Aside) cover it. Four controls remain in the settings window, and the backend clamps and re-announces every change:

| Setting | Default |
| --- | --- |
| Sound (one soft chime per arrival) | on |
| Quiet hours window | off, 22:00–07:00 |
| Autostart | controlled by the OS login setting |
| Language | auto (system), zh / en |

Automatic update checks are configured in About and default to on. "Not now" lives in the tray, not in settings: Focus defers everything, Pause silences an hour, Later snoozes one cue. The on-disk config carries a `SchemaVersion` marker (v5); older on-disk schemas migrate, keeping your language, quiet hours, sound and Mubi position; a file without a known marker is foreign and falls back to defaults.

### Command line for agents

`racket app/cli.rkt` exposes the same records and settings to scripts and AI agents: `history`, `config`, `paths`, `autostart` read; `set-sound`, `set-language`, `set-quiet-hours`, `set-auto-update`, `set-data-dir`, `set-sync-dir`, `set-autostart` write. Results are JSON; `--help` lists every command. Settings written this way apply the next time MoveBit starts. Acknowledging or snoozing a reminder is deliberately not a command: a break only counts when you say so.

## Build from source

Prerequisites: [Racket CS](https://racket-lang.org) (9.x), the [rivet](https://github.com/turlamai-labs/rivet) CLI linked into it, and per-host toolchains (Visual Studio with WinUI for Windows, Xcode for macOS).

```bash
git clone https://github.com/turlamai-labs/rivet.git ../rivet
raco pkg install --auto --no-docs --link ../rivet/rivet ../rivet/rivet-cli
raco pkg install --auto --no-docs db-lib

raco rivet doctor        # toolchain self-check
raco test racket/        # domain core tests
raco rivet build         # generate the client, compile the backend, build this platform's host
```

## Release process

1. Bump the single-source `VERSION` file; `scripts/check-release-version.sh` enforces `VERSION == rivet.rktd`, and the release tag must equal it too (for example `0.3.1` ↔ `v0.3.1`).
2. Add a `CHANGELOG.md` section for the version — the release validate job greps for it.
3. Prepare a same-repository `release/vX.Y.Z` PR with matching generated version carriers; merge only after CI, packaged acceptance, manual qualification and explicit release approval.
4. The version workflow checks the merged PR, approval, signing configuration and exact-main CI/acceptance before creating and dispatching the tag. Release automation builds macOS DMG + portable ZIP (arm64 and x64) and the Windows MSI + portable ZIP — six assets — plus one consolidated `SHA256SUMS` manifest and the signed `update-manifest.json`; one GitHub Release is created only after every required package succeeds, with the release notes taken from the matching CHANGELOG section.

## Roadmap

- [x] Tray icon with quick actions (open / pause / exit) on Windows
- [x] In-app signed-manifest updates on the native hosts: cancellable downloads, Windows MSI self-update through a passive msiexec handoff, and backup + rollback around the zip swap.
- [x] Cancellation, signature-rejection and rollback evidence at the updater test level (`racket/tests/update-test.rkt`, runs on CI).
- [x] Fresh-start baseline with the signed update feed live (`update-manifest.json` on every release).
- [ ] Live N→N+1 update evidence recorded for every supported install shape (the updater tests prove the mechanics; a recorded real update per shape is still to do).
- [ ] Windows publisher code signing; retain macOS signing and notarization as stable-release gates.
- [ ] Windows gesture-motion polish measurements (packaged desktop review, #56 D4)
- **Not planned: mobile (iOS / iPadOS / Android) and watchOS.** MoveBit guards against long uninterrupted sitting at a desk — a problem that only exists where people work at a computer for hours. On phones and tablets people stand, walk, or recline, so there is nothing to guard against. The product is desktop cross-platform by design: macOS and Windows.

## License

[BUSL-1.1](LICENSE)
