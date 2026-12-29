#!/usr/bin/env bash
set -euo pipefail
export LIBGL_ALWAYS_SOFTWARE=1 SDL_AUDIODRIVER=dummy
work=$(mktemp -d)
openbox > "$work/openbox.log" 2>&1 &
wm=$!
trap 'kill "$wm" 2>/dev/null || true' EXIT
tar -xf dist/exoncore-linux-x64.tar.gz -C "$work"
for app in /opt/exoncore "$work/exoncore"; do
  for binary in "$app/exoncore" "$app/lib/libexon_bridge.so"; do
    ldd "$binary" > "$work/deps"
    if grep 'not found' "$work/deps"; then exit 1; fi
  done
  echo "Starting $app"
  "$app/exoncore" > "$work/log" 2>&1 &
  pid=$!
  sleep 10
  cat "$work/log"
  kill -0 "$pid"
  window=$(xdotool search --onlyvisible --name ExonCore | head -1)
  xdotool windowactivate --sync "$window" key --clearmodifiers alt+F4
  for _ in {1..20}; do
    kill -0 "$pid" 2>/dev/null || break
    sleep 0.5
  done
  if kill -0 "$pid" 2>/dev/null; then
    echo "Window failed to close"
    kill -KILL "$pid"
    exit 1
  fi
  wait "$pid"
  echo "Window opened and closed normally"
done
for core in fceumm stella vice_x64; do
  echo "Fetching $core"
  curl --connect-timeout 10 --max-time 45 --retry 3 --retry-all-errors -fsSL "https://buildbot.libretro.com/nightly/linux/x86_64/latest/${core}_libretro.so.zip" -o "$work/$core.zip"
  unzip -q "$work/$core.zip" -d "$work"
done
tester=$(find build/linux/x64/release -type f -name exon_bridge_e2e -print -quit)
LD_LIBRARY_PATH=/opt/exoncore/lib timeout -k 5 90 stdbuf -oL "$tester" "$work" "$work"/*_libretro.so
