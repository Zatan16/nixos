#!/bin/sh
# Patch the GDK-Proton engine's xgameruntime.dll before the launcher starts.
#
# The packaged Flarial launcher (2026.11.2.347) pins engine native20, whose
# GDKC_InitAPI refuses a game built against Gaming Services 7849 with
# E_GAMERUNTIME_VERSION_MISMATCH. Minecraft then exits with code 0 before a
# window opens and the launcher only reports "Minecraft exited before
# injection" (flarialmc/linux#21, Wyze3306/BedrockOnLinux#274).
#
# patch-engine.py skips that version comparison and applies Flarial's
# certificate fix, so the pinned engine keeps working with the current game.
# It is idempotent; the launcher's own patch step then sees "already applied".
#
# A fresh install downloads the engine only when the launcher first runs. In
# that case a small background watcher patches the DLL as soon as it appears,
# while the launcher is still downloading/preparing, so the very first game
# launch already works.
#
# The package's bootstrap wrapper starts the launcher under steam-run (FHS)
# so the launcher, umu/pressure-vessel, the game and the injector all share
# one mount namespace and one /tmp. Wine puts its server socket in
# /tmp/.wine-<uid>; if only umu ran under steam-run, the injector (outside)
# would start a second wineserver and never find Minecraft ("stale Wine
# session", injector exit 3). All paths are substituted by package.nix.

set -eu

PATH="@PATH@"
PYTHON3="@PYTHON3@"
export PATH

DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
DLL="$DATA_HOME/Flarial/Linux/proton/GDK-Proton-xuser/files/lib/wine/x86_64-windows/xgameruntime.dll"

patch_now() {
    "$PYTHON3" "@PATCH_ENGINE@" "$DLL"
}

if [ -f "$DLL" ]; then
    if ! patch_now >&2; then
        echo "flarial-launcher: warning: could not patch the GDK engine at $DLL;" >&2
        echo "flarial-launcher: Minecraft may exit before its window opens." >&2
    fi
else
    # First run: the launcher downloads the engine before launching the game.
    # Patch it as soon as it lands (up to 10 minutes), out of the way.
    LOG_DIR="$DATA_HOME/Flarial/Linux/logs"
    mkdir -p "$LOG_DIR"
    (
        i=0
        while [ ! -f "$DLL" ] && [ "$i" -lt 300 ]; do
            sleep 2
            i=$((i + 1))
        done
        if [ -f "$DLL" ]; then patch_now; fi
    ) </dev/null >"$LOG_DIR/engine-patch.log" 2>&1 &
fi

exec "@STEAM_RUN@" "@WRAPPED@" "$@"
