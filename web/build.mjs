// Publishes the static site into web/public. No dependencies: `node web/build.mjs`.
// VERSION stays in web/ so Hosting never serves it.
import { cpSync, mkdirSync, readdirSync, rmSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = dirname(fileURLToPath(import.meta.url));
const out = join(root, 'public');
const skip = new Set(['public', 'VERSION', 'build.mjs']);

rmSync(out, { recursive: true, force: true });
mkdirSync(out, { recursive: true });

for (const name of readdirSync(root)) {
  if (skip.has(name) || name.startsWith('.')) continue;
  cpSync(join(root, name), join(out, name), { recursive: true });
}

console.log(`Built site into ${out}`);
