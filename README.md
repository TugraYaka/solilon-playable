# Solilon Playable

A macOS launcher and Wine setup for running Windows Steam games on Apple silicon, aiming for a
steady frame rate on titles without anti-cheat.

Solilon Playable drives a CrossOver 26 based Wine build with Apple's D3DMetal (DirectX 11/12)
and, per game, DXMT or Wine's own renderer. A SwiftUI app shows the Steam library, starts games
and keeps per-game settings.

## What is in this repository

| Path | What it is |
|---|---|
| `launcher/` | The SwiftUI app (`build.sh` builds `Solilon Playable.app`) |
| `playable.sh` | The command-line launcher: prefixes, runtime selection, Steam start, per-process environment |
| `patches/` | Patches for the CrossOver 26.0.0 Wine sources (see below) |
| `tools/` | Small test programs: D3D11/D3D12 probes, display mode and XInput tests, window capture helpers |

## What is not in it

These are not redistributable or are personal, so each user provides their own:

- **CrossOver 26 Wine build.** Built from CodeWeavers' published CrossOver 26.0.0 sources with the
  patches below. CrossOver itself is a commercial product of CodeWeavers.
- **D3DMetal.** Part of Apple's Game Porting Toolkit; install it from Apple under Apple's terms.
- **DXMT, DXVK, MoltenVK, SDL2.** Install them from their own projects.
- **Wine prefixes, Steam, games and saves.**

## Patches

All apply to the CrossOver 26.0.0 Wine sources (LGPL-2.1, like Wine):

- `crossover26-winemac-cross-process-child.patch`: shows Steam's out-of-process browser windows.
- `crossover26-native-file-dialogs.patch`: macOS open/save panels instead of Wine's file dialogs.
- `crossover26-ntdll-d3dmetal-agility-strerror_s.patch`: per-process D3DMetal/DXMT choice, Agility
  SDK `D3D12Core.dll` loading, `_strerror_s`.
- `crossover26-gdi32-d3dkmt-scheduling-priority.patch`: stubs Chromium-based helpers need.
- `crossover26-loader-gamemode.patch`: marks the Wine loader as a game for macOS Game Mode.

## Building the launcher

```sh
./launcher/build.sh
```

Requires Xcode (the macOS SDK) on Apple silicon, macOS 14 or later.

## Status

Personal project, work in progress. Tested on an M4 Pro with 24 GB.

## License

MIT (see `LICENSE`), except `patches/`: they modify Wine/CrossOver sources and are under the
LGPL-2.1, like Wine.
