.pragma library
// Vigía (ESQUEMA M5.T1.S2, modelo: Watchdog.js de Super Folder Lock): un proceso aparte que
// espera la muerte del shell y ENCIENDE todo lo bloqueado. Sin él, un crash o un
// `omarchy restart shell` dejaría un teclado apagado sin nadie que lo encienda.
//
// - Lo lanza el servicio con execDetached (sobrevive al shell) al bloquear algo y, mientras
//   haya algo bloqueado, cada 30 s: si murió, vuelve a nacer.
// - Uno solo a la vez: `flock -n` sobre watchdog.lock; el repetido sale en el acto.
// - Sale solo cuando ya no hay nada bloqueado (no existe state.json).
// - Al disparar deja la hora en watchdog.last (evidencia para las pruebas; sin datos).

function command(shellPid, lockPath, runDir) {
  var pid = Math.round(Number(shellPid) || 0)
  if (!(pid > 1) || !lockPath || !runDir) return null
  var script =
    'umask 077; pid="$1"; helper="$2"; dir="$3"; mkdir -p "$dir" && chmod 700 "$dir" || exit 0; '
    + 'exec 9>"$dir/watchdog.lock"; flock -n 9 || exit 0; '
    + 'while kill -0 "$pid" 2>/dev/null; do [ -e "$dir/state.json" ] || exit 0; sleep 1; done; '
    + 'python3 -I "$helper" on-all >/dev/null 2>&1; date +%s > "$dir/watchdog.last"'
  return ["sh", "-c", script, "skl-watchdog", String(pid), lockPath, runDir]
}
