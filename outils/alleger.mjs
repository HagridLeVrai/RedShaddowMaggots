// Allège un maillage : node alleger.mjs DOSSIER. Lit positions.bin (float32 x3), indices.bin (uint32) et part.txt (part de triangles à garder),
// écrit nouveaux.bin (uint32, mêmes numéros de sommets). Les coutures de texture et les bords ne bougent pas.
// Installer une fois : npm install meshoptimizer, puis NODE_MODULES_JEU=le dossier node_modules.
import { readFileSync, writeFileSync } from 'fs';
import { pathToFileURL } from 'url';
const { MeshoptSimplifier: S } = await import(pathToFileURL(process.env.NODE_MODULES_JEU + '/meshoptimizer/index.js'));
await S.ready;
const d = process.argv[2] + '/', lire = (n, T) => new T(new Uint8Array(readFileSync(d + n)).buffer);
const p = lire('positions.bin', Float32Array), i = lire('indices.bin', Uint32Array), part = parseFloat(readFileSync(d + 'part.txt', 'utf8'));
const [r, erreur] = S.simplify(i, p, 3, Math.max(3, Math.floor(i.length * part / 3) * 3), 0.05, ['LockBorder']);
writeFileSync(d + 'nouveaux.bin', new Uint8Array(r.buffer, r.byteOffset, r.byteLength));
console.log(i.length / 3, '->', r.length / 3, 'erreur', erreur.toFixed(4));
