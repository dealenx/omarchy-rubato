#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
cleanup() {
  for pid in ${compositor:-} ${audio:-}; do
    kill "$pid" 2>/dev/null || true
    wait "$pid" || true
  done
  rm -rf "$work"
}
trap cleanup EXIT
export OMARCHY_PATH=${OMARCHY_PATH:-/usr/share/omarchy}
mkdir "$work/config"
for module in Commons Ui; do
  ln -s "$OMARCHY_PATH/shell/$module" "$work/config/$module"
done
cp tests/shell.qml tests/Fixture.qml "$work/config/"
export RUBATO_URL="$(node -p 'require("url").pathToFileURL(process.cwd() + "/").href')"
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_QPA_PLATFORMTHEME= QT_STYLE_OVERRIDE=
unset WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE RUBATO_BENCH
export RUBATO_LIVE_COVERS=0 RUBATO_LIVE=0 RUBATO_PANEL=0 RUBATO_BUS_TEST=0
original_runtime=${XDG_RUNTIME_DIR:-/run/user/$UID}
export XDG_CACHE_HOME="$work/cache" XDG_RUNTIME_DIR="$work"
echo "<busconfig><type>session</type><listen>unix:tmpdir=$work</listen><policy context=\"default\"><allow send_destination=\"*\"/><allow receive_sender=\"*\"/><allow own=\"*\"/></policy></busconfig>" > "$work/bus.conf"
limit=35
runner=(dbus-run-session --config-file="$work/bus.conf" --)
if [[ ${1:-} == --live || ${1:-} == --live-covers ]]; then
  if [[ $1 == --live-covers ]]; then export RUBATO_LIVE_COVERS=1 XDG_STATE_HOME="$work/state"; fi
  export DBUS_SESSION_BUS_ADDRESS=${DBUS_SESSION_BUS_ADDRESS:-unix:path=$original_runtime/bus}
  export RUBATO_LIVE=1
  export PIPEWIRE_RUNTIME_DIR="$original_runtime"
  runner=()
else
  unset PIPEWIRE_REMOTE PIPEWIRE_CORE PIPEWIRE_CONFIG_DIR PIPEWIRE_CONFIG_NAME
  export PIPEWIRE_RUNTIME_DIR="$work"
  export XDG_STATE_HOME="$work/state"
  if [[ ${1:-} == --mpris || ${1:-} == --focus ]]; then
    export RUBATO_BUS_TEST=1
    runner+=(/usr/bin/python3 -B tests/mpris.py)
  fi
  if [[ ${1:-} == --history ]]; then
    export RUBATO_BUS_TEST=history
    limit=50
  fi
  if [[ ${1:-} == --benchmark ]]; then
    seconds=${2:-5}
    [[ "$seconds" =~ ^[1-9][0-9]{0,3}$ ]] || exit 2
    limit=$((seconds * 2 + 30))
    runner+=(/usr/bin/python3 -B tests/benchmark.py "$seconds")
  fi
  if [[ ${1:-} == --focus ]]; then
    export XDG_CONFIG_HOME="$work/config" RUBATO_BUS_TEST=focus
    mkdir -p "$XDG_CONFIG_HOME/pipewire/pipewire.conf.d"
    cat > "$XDG_CONFIG_HOME/pipewire/pipewire.conf.d/99-test.conf" <<'CONF'
context.objects = [
  { factory = adapter args = { factory.name = support.null-audio-sink node.name = TestHeadphones media.class = Audio/Sink audio.position = [ FL FR ] } }
  { factory = adapter args = { factory.name = support.null-audio-sink node.name = TestSpeakers media.class = Audio/Sink audio.position = [ FL FR ] } }
  { factory = metadata args = { metadata.name = default } }
]
CONF
  fi
  pipewire >"$work/audio.log" 2>&1 &
  audio=$!
  for _ in {1..50}; do [[ -S "$work/pipewire-0" ]] && break; sleep 0.05; done
  [[ -S "$work/pipewire-0" ]] || { cat "$work/audio.log"; exit 1; }
  export PIPEWIRE_REMOTE="$work/pipewire-0"
  if [[ ${1:-} == --focus ]]; then
    pw-metadata -n default 0 default.audio.sink '{"name":"TestHeadphones"}' Spa:String:JSON
  fi
  if [[ ${1:-} == --audio ]]; then
    cp tests/audio.qml "$work/config/shell.qml"
    runner+=(/usr/bin/python3 -B tests/audio.py)
  fi
fi
RUBATO_CAPTURE=${2:-}
if [[ ${1:-} == --host ]]; then
  export HOME="$work/home" XDG_CONFIG_HOME="$work/home/.config"
  mkdir -p "$XDG_CONFIG_HOME"
  cp tests/host.qml "$work/config/shell.qml"
fi
if [[ ${1:-} == --panel || ${1:-} == --host ]]; then
  unset SWAYSOCK DISPLAY
  printf 'output * mode 1280x720\n' > "$work/sway.conf"
  case "${3:-}" in
    dual)
      export WLR_HEADLESS_OUTPUTS=2
      printf 'output HEADLESS-1 scale 1.5\noutput HEADLESS-2 mode 1920x1080\n' >> "$work/sway.conf" ;;
    art|wide|rounded)
      export HOME="$work/home" XDG_CONFIG_HOME="$work/home/.config"
      mkdir -p "$HOME/Music" "$XDG_CONFIG_HOME"
      if [[ $3 == rounded ]]; then
        unset QT_QUICK_BACKEND
        export QSG_RHI_BACKEND=opengl LIBGL_ALWAYS_SOFTWARE=1
      fi
      /usr/bin/python3 -I - "$HOME/Music/album.png" "$3" <<'ART'
import gi
import sys
gi.require_version("GdkPixbuf", "2.0")
from gi.repository import GdkPixbuf
cover = GdkPixbuf.Pixbuf.new(GdkPixbuf.Colorspace.RGB, False, 8, 640, 360 if sys.argv[2] == "wide" else 640)
cover.fill(0xffc245ff)
cover.savev(sys.argv[1], "png", [], [])
ART
      ;;
    players-small)
      printf 'output * mode 800x400\n' > "$work/sway.conf" ;;
    preview)
      printf 'output * mode 960x640 scale 2 bg #101b1d solid_color\n' > "$work/sway.conf" ;;
  esac
  WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 WLR_RENDERER=pixman sway -c "$work/sway.conf" >"$work/sway.log" 2>&1 &
  compositor=$!
  for _ in {1..100}; do [[ -S "$work/wayland-1" ]] && break; sleep 0.05; done
  [[ -S "$work/wayland-1" ]] || { cat "$work/sway.log"; exit 1; }
  export WAYLAND_DISPLAY=wayland-1 QT_QPA_PLATFORM=wayland RUBATO_PANEL=1
  export RUBATO_PAGE=${3:-}
  if [[ -n ${RUBATO_CAPTURE:-} ]]; then
    (sleep 2; grim "$RUBATO_CAPTURE") &
  fi
fi
timeout -k 1 "$limit" "${runner[@]}" qs -p "$work/config" --no-color 2>&1 | tee "$work/log"
grep -q RUBATO_PASS "$work/log"
if [[ ${1:-} == --history ]]; then
  [[ ! -e "$work/state/omarchy-rubato/history.json" ]]
fi
if grep -Eq "TypeError|ReferenceError|Error:|Binding loop|WARN scene|ERROR" "$work/log"; then exit 1; fi
