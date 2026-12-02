#!/usr/bin/env bash
# Carga el código nuevo: tests en verde y `omarchy restart shell`. Quickshell compila los plugins al
# arrancar y no vigila esta carpeta (está fuera de su config): disable/enable o rescanPlugins
# vuelven a crear el servicio con el QML VIEJO (comprobado 2026-11-28).
# Lenin autorizó reiniciar libremente (2026-11-28): vuelve a bloquear sus workspaces privados.
set -euo pipefail
cd "$(dirname "$0")"
./run.sh >/dev/null 2>&1 || { ./run.sh; echo "tests en rojo: no se reinicia"; exit 1; }
ID=leninzapata.super-keyboard-lock
omarchy restart shell >/dev/null 2>&1 || true
for _ in $(seq 120); do out=$(omarchy-shell "$ID" status 2>/dev/null || true); case "$out" in "{"*) echo "$out"; exit 0;; esac; sleep 0.25; done
echo "no volvió a cargar"; exit 1
