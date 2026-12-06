#!/bin/sh
# niri runs XWayland through xwayland-satellite, which does not implement the
# EWMH _NET_CLIENT_LIST property. The Flarial launcher's stale-instance
# watchdog lists windows with `xprop -root _NET_CLIENT_LIST`; an empty answer
# makes it treat a healthy running game as windowless and kill it 60 s after
# it starts (GameWatch.cs: NeverShown = 60 s). Synthesize the list from the
# root window's children instead; the game's _NET_WM_PID is set by Wine and
# matches the pid the watchdog looks for.
#
# Every other xprop invocation is passed through unchanged.
if [ "$#" -eq 2 ] && [ "$1" = "-root" ] && [ "$2" = "_NET_CLIENT_LIST" ]; then
    # Real X11 window managers provide the property; use it when it exists.
    out=$("@XPROP@" "$@" 2>/dev/null) || out=
    case "$out" in
        *'#'*)
            printf '%s\n' "$out"
            exit 0
            ;;
    esac

    ids=$("@XWININFO@" -root -children 2>/dev/null | "@SED@" -n 's/^ *\(0x[0-9a-fA-F][0-9a-fA-F]*\).*/\1/p')
    [ -n "$ids" ] || exit 1
    printf '_NET_CLIENT_LIST(WINDOW): window id # '
    sep=
    for id in $ids; do
        printf '%s%s' "$sep" "$id"
        sep=', '
    done
    printf '\n'
    exit 0
fi

exec "@XPROP@" "$@"
