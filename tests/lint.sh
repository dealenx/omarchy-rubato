#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
imports=$(mktemp -d)
trap 'rm -rf "$imports"' EXIT
ln -s "${OMARCHY_PATH:-/usr/share/omarchy}/shell" "$imports/qs"
# Host facades, singleton tokens and Loader.item are declared as QtObject.
# qmllint cannot infer dynamic members. Runtime smoke tests cover those.
if ! /usr/lib/qt6/bin/qmllint --ignore-settings -I "$imports" --missing-property info \
  --max-warnings 0 *.qml ui/*.qml audio/*.qml >"$imports/log" 2>&1; then
  cat "$imports/log"
  exit 1
fi
omarchy plugin validate .
