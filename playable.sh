#!/bin/zsh
set -e

ROOT="${0:A:h}"
BACKEND="${BACKEND:-crossover}"
case "$BACKEND" in
  crossover)
    WINEBIN="$ROOT/runtime/Wine CrossOver.app/Contents/Resources/wine/bin"
    export WINEPREFIX="${PLAYABLE_PREFIX:-$ROOT/prefixes/cx}"
    export PLAYABLE_D3DMETAL_DIR="${WINEBIN:h}/lib/d3dm"
    export PLAYABLE_DXMT_DIR="${WINEBIN:h}/lib/dxmt"
    export PLAYABLE_GAMES_CONF="$ROOT/config/games.conf"
    NVIDIA="D3DM_VENDOR_ID=0x10de,D3DM_DEVICE_ID=0x2786,D3DM_DEVICE_DESCRIPTION=NVIDIA GeForce RTX 4070"
    export PLAYABLE_PROCESS_ENV="${PLAYABLE_PROCESS_ENV:-gta5_enhanced.exe:$NVIDIA;cyberpunk2077.exe:$NVIDIA,D3DM_ENABLE_METALFX=1}"
    EXCLUDE="steam.exe;steamservice.exe;gameoverlayui64.exe;launcher.exe;launcherpatcher.exe;rockstarservice.exe;playgtav.exe;explorer.exe;services.exe;winedevice.exe;rpcss.exe;plugplay.exe"
    [[ "${STEAM_UI:-vulkan}" == "d3dmetal" ]] || EXCLUDE="steamwebhelper.exe;$EXCLUDE"
    EXTRA_ARGS="redprelauncher.exe=--launcher-skip;redlauncher.exe=--launcher-skip;gta5.exe=!-scEnableOverlayV3 -scDisableOverlayV3;gta5_enhanced.exe=!-scEnableOverlayV3 -scDisableOverlayV3"
    [[ "${STEAM_UI:-vulkan}" == "d3dmetal" ]] && EXTRA_ARGS="steamwebhelper.exe=--ui-disable-partial-swap;$EXTRA_ARGS"
    export PLAYABLE_EXTRA_ARGS="${PLAYABLE_EXTRA_ARGS:-$EXTRA_ARGS}"
    export PLAYABLE_LOG_DIR="$ROOT/logs"
    mkdir -p "$PLAYABLE_LOG_DIR"
    export PLAYABLE_D3DMETAL_EXCLUDE="${PLAYABLE_D3DMETAL_EXCLUDE:-$EXCLUDE}"
    ;;
  *)
    WINEBIN="$ROOT/runtime/Wine Devel.app/Contents/Resources/wine/bin"
    export WINEPREFIX="$ROOT/prefixes/steam"
    ;;
esac
export PATH="$WINEBIN:$PATH"
export DYLD_FALLBACK_LIBRARY_PATH="${WINEBIN:h}/lib:/usr/lib"
[[ -n "$PLAYABLE_INSERT_DYLIB" ]] && export DYLD_INSERT_LIBRARIES="$PLAYABLE_INSERT_DYLIB"
export VK_DRIVER_FILES="${WINEBIN:h}/share/vulkan/icd.d/MoltenVK_icd.json"
export VK_ICD_FILENAMES="$VK_DRIVER_FILES"
export WINEDEBUG="${WINEDEBUG:--all}"
export WINEESYNC=1
export WINEMSYNC=1
if [[ "$BACKEND" == "crossover" ]]; then
  export PLAYABLE_HUD="${HUD:-0}" MTL_HUD_ENABLED=0
else
  export MTL_HUD_ENABLED="${HUD:-0}"
fi
export DXVK_ASYNC=1
export SDL_JOYSTICK_ALLOW_BACKGROUND_EVENTS=1
export MVK_CONFIG_LOG_LEVEL="${MVK_CONFIG_LOG_LEVEL:-0}"

case "$BACKEND" in
  dxvk) export WINEDLLOVERRIDES="${WINEDLLOVERRIDES:-d3d11,d3d10core=n,b}" ;;
  wined3d) export WINEDLLOVERRIDES="${WINEDLLOVERRIDES:-d3d11,d3d10core=b}" ;;
  crossover) export WINEDLLOVERRIDES="${WINEDLLOVERRIDES:-mscoree,mshtml=}" ;;
esac

STEAM="C:\\Program Files (x86)\\Steam\\steam.exe"
if [[ "$BACKEND" == "crossover" && "${STEAM_UI:-vulkan}" == "d3dmetal" ]]; then
  STEAM_FLAGS=(${=STEAM_ARGS:--cef-force-gpu -cef-disable-occlusion -cef-disable-sandbox})
elif [[ "$BACKEND" == "crossover" ]]; then
  STEAM_FLAGS=(${=STEAM_ARGS:--cef-force-gpu -cef-use-vulkan -cef-disable-occlusion -cef-disable-sandbox})
else
  STEAM_FLAGS=(${=STEAM_ARGS:--cef-force-gpu -cef-use-vulkan -cef-disable-occlusion})
fi

case "${1:-steam}" in
  steam)
    pgrep -f 'Steam.steam\.exe' >/dev/null || pkill -f 'steamwebhelper\.exe|steamerrorreporter|SteamService\.exe' || true
    exec wine "$STEAM" $STEAM_FLAGS
    ;;
  bigpicture-off)
    exec wine "$STEAM" steam://close/bigpicture
    ;;
  game)
    exec wine "$STEAM" $STEAM_FLAGS -applaunch "$2"
    ;;
  hires)
    if [[ "$2" == "off" ]]; then mode=n; dpi=96; else mode=y; dpi=192; fi
    wine reg add "HKCU\\Software\\Wine\\Mac Driver" /v RetinaMode /t REG_SZ /d $mode /f
    wine reg add "HKCU\\Control Panel\\Desktop" /v LogPixels /t REG_DWORD /d $dpi /f
    wine reg add "HKLM\\System\\CurrentControlSet\\Hardware Profiles\\Current\\Software\\Fonts" /v LogPixels /t REG_DWORD /d $dpi /f
    ;;
  controller)
    for id in 054c/0ce6 054c/0df2 054c/05c4 054c/09cc; do
      key="HKLM\\System\\CurrentControlSet\\Services\\WineBus\\Devices\\$id"
      if [[ "$2" == "xbox" ]]; then
        wine reg add "$key" /v Hidraw /t REG_DWORD /d 0 /f
      else
        wine reg delete "$key" /f 2>/dev/null || true
      fi
    done
    ;;
  kill)
    wineserver -k
    ;;
  cfg)
    exec wine winecfg
    ;;
  *)
    exec wine "$@"
    ;;
esac
