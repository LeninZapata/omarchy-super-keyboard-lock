#!/usr/bin/env bash
# Entorno de pruebas para los auxiliares: un $HOME y un $XDG_RUNTIME_DIR propios, para que
# bin/skl-* nunca toquen los ajustes ni el estado reales de Lenin.
#
#   tests/sandbox.sh new            → crea uno y escribe su ruta (base)
#   tests/sandbox.sh run BASE cmd…  → corre cmd con HOME=BASE/home y XDG_RUNTIME_DIR=BASE/run
#   tests/sandbox.sh clean BASE     → lo borra
set -euo pipefail

new() {
  local base
  base=$(mktemp -d /tmp/skl-sandbox.XXXXXX)
  mkdir -p "$base/home" "$base/run"
  chmod 700 "$base/home" "$base/run"
  echo "$base"
}

run() {
  local base="$1"; shift
  env -u XDG_CONFIG_HOME -u XDG_CACHE_HOME -u XDG_DATA_HOME -u XDG_STATE_HOME \
    HOME="$base/home" XDG_RUNTIME_DIR="$base/run" XDG_CACHE_HOME="$base/home/.cache" \
    XDG_DATA_HOME="$base/home/.local/share" XDG_CONFIG_HOME="$base/home/.config" \
    XDG_STATE_HOME="$base/home/.local/state" "$@"
}

clean() {
  local base="$1"
  case "$base" in /tmp/skl-sandbox.*) ;; *) echo "no es un sandbox: $base" >&2; exit 1 ;; esac
  rm -rf "$base"
}

case "${1:-}" in
  new) new ;;
  run) shift; run "$@" ;;
  clean) clean "$2" ;;
  *) sed -n '2,7p' "$0"; exit 1 ;;
esac
