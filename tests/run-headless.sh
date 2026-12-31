#!/bin/sh
# Runs a command inside a private, invisible Wayland session, away from your
# desktop and your settings. Needs kwin_wayland.
set -eu
dir=$(mktemp -d)
cleanup() {
  pkill -TERM -f -- "--socket playt-test-$$ " 2>/dev/null || true
  rm -rf "$dir"
}
trap cleanup EXIT
trap 'exit 1' INT TERM
export XDG_CONFIG_HOME="$dir/config" XDG_STATE_HOME="$dir/state" XDG_CACHE_HOME="$dir/cache"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_STATE_HOME" "$XDG_CACHE_HOME"
export QT_QPA_PLATFORMTHEME=generic
export PLAYT_MPV_OPTIONS="${PLAYT_MPV_OPTIONS:-ao=null}"
{ echo '#!/bin/sh'; printf 'export QT_QPA_PLATFORM=wayland\n'
  for arg in "$@"; do printf "'%s' " "$arg"; done
  printf '> "%s/out" 2>&1\necho $? > "%s/status"\n' "$dir" "$dir"; } > "$dir/run"
chmod +x "$dir/run"
dbus-run-session -- kwin_wayland --virtual --width 1600 --height 1000 --no-lockscreen \
  --no-global-shortcuts --socket "playt-test-$$" "$dir/run" >"$dir/kwin.log" 2>&1 &
session=$!
# Services started on the private bus must not inherit our stdout, or whoever
# reads it waits for them; hence the log files. The compositor may outlive its
# client, so end it ourselves.
while [ ! -s "$dir/status" ] && kill -0 "$session" 2>/dev/null; do sleep 0.1; done
pkill -TERM -f -- "--socket playt-test-$$ " 2>/dev/null || true
wait "$session" 2>/dev/null || true
[ -s "$dir/status" ] || { cat "$dir/kwin.log"; exit 1; }
cat "$dir/out"
exit "$(cat "$dir/status")"
