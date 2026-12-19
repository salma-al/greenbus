// The material_symbols_icons package ships three icon fonts. The app uses only
// the Outlined one (tree-shaken to ~80 KB); the Rounded and Sharp fonts are not
// tree-shaken (~24 MB) and Flutter web would download them at startup.
// Drop them from the web build and its font manifest.
import { readFileSync, writeFileSync, rmSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const web = fileURLToPath(new URL('../../app/build/web/assets/', import.meta.url));
const unused = ['MaterialSymbolsRounded', 'MaterialSymbolsSharp'];
const manifestPath = web + 'FontManifest.json';
const manifest = JSON.parse(readFileSync(manifestPath, 'utf8'));
const kept = manifest.filter((f) => !unused.some((u) => f.family.endsWith(u)));
writeFileSync(manifestPath, JSON.stringify(kept));
for (const u of unused) rmSync(`${web}packages/material_symbols_icons/lib/fonts/${u}.ttf`, { force: true });
console.log(`Dropped ${manifest.length - kept.length} unused icon fonts from the web build.`);
