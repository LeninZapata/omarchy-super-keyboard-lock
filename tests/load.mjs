// Carga un .js de QML (.pragma library) en node: sus funciones quedan en el contexto devuelto.
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import { fileURLToPath } from 'node:url';
const dir = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
export const load = (f) => { const ctx = {}; vm.runInNewContext(fs.readFileSync(path.join(dir, f), 'utf8').replace('.pragma library', ''), ctx); return ctx; };
export const plain = (o) => JSON.parse(JSON.stringify(o));
