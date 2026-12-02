// Toda clave que el código pide a i18n existe en en.json: las literales t("…") y las familias
// que se arman con un prefijo (row.locked.<reason>, refusal.<why>, why.<why>, button.<b>, general.<x>).
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
const dir = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const en = JSON.parse(fs.readFileSync(path.join(dir, 'i18n', 'en.json'), 'utf8'));
let fails = 0;
const files = fs.readdirSync(dir).filter(f => f.endsWith('.qml'));
for (const f of files) {
  const src = fs.readFileSync(path.join(dir, f), 'utf8');
  for (const m of src.matchAll(/\bt\("([a-zA-Z0-9_.-]+)"\)/g)) if (!(m[1] in en)) { console.error(`${f}: falta "${m[1]}"`); fails++; }
}
const families = {
  'row.locked.': ['manual', 'idle', 'plug', 'app', 'schedule'],
  'refusal.': ['last-exit', 'not-armed', 'not-lockable', 'unknown'],
  'why.': ['virtual', 'system', 'no-keyboard', 'no-pointer'],
  'button.': ['right', 'middle'],
  'general.': ['showBarIcon', 'notifyOnLock', 'showUnlockHint'],
  'day.': ['0', '1', '2', '3', '4', '5', '6'],
  'kind.': ['keyboard', 'mouse', 'touch'],
};
for (const [p, list] of Object.entries(families)) for (const k of list) if (!(p + k in en)) { console.error(`falta "${p + k}"`); fails++; }
if (fails) process.exit(1);
console.log('i18n keys ok');
