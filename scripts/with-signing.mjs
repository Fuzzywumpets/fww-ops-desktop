// with-signing.mjs — run electron-builder with code-signing wired up from env.
//
// WHY THIS EXISTS: the Windows code-signing cert lives in Doppler under the
// namespaced names WINDOWS_CSC_LINK / WINDOWS_CSC_KEY_PASSWORD (so it sits beside
// every other FWW secret), but electron-builder reads the UNprefixed CSC_LINK /
// CSC_KEY_PASSWORD. This shim maps one onto the other so the documented build
// command `doppler run -- npm run dist` signs with zero extra flags, and CI can
// pass the same WINDOWS_CSC_* secrets through untouched.
//
// SIGNING IS OPTIONAL: with no cert in the env this builds UNSIGNED instead of
// failing (CSC_IDENTITY_AUTO_DISCOVERY=false stops electron-builder hunting the
// Windows cert store and erroring). So a plain `npm run dist` still works for a
// throwaway local build; only a signed release needs the Doppler/CI cert.
//
// DEPENDS: the env names below (WINDOWS_CSC_LINK / WINDOWS_CSC_KEY_PASSWORD) must
// match (1) the Doppler secret names in fww-shared/prd and (2) the `env:` block in
// .github/workflows/build.yml. Rename in one place = rename in all three.
// SYNC: package.json "dist"/"dist:dir" scripts invoke this file — keep the path in
// step with any move of scripts/with-signing.mjs.

import { spawnSync } from 'node:child_process';

const env = { ...process.env };

// Accept either the electron-builder names (if already set) or the Doppler names.
const link = env.CSC_LINK || env.WINDOWS_CSC_LINK;
const pass = env.CSC_KEY_PASSWORD || env.WINDOWS_CSC_KEY_PASSWORD;

if (link && pass) {
  env.CSC_LINK = link;
  env.CSC_KEY_PASSWORD = pass;
  // Belt-and-braces: never let electron-builder fall back to store discovery.
  delete env.CSC_IDENTITY_AUTO_DISCOVERY;
  console.log('[with-signing] signing cert present — building SIGNED');
} else {
  env.CSC_IDENTITY_AUTO_DISCOVERY = 'false';
  console.log('[with-signing] no signing cert in env — building UNSIGNED');
}

const args = process.argv.slice(2);
if (args.length === 0) {
  console.error('[with-signing] usage: node scripts/with-signing.mjs electron-builder [args...]');
  process.exit(2);
}

// shell:true on Windows so the node_modules/.bin/*.cmd shim (electron-builder.cmd)
// resolves off the PATH npm already augmented for this script.
const result = spawnSync(args[0], args.slice(1), {
  stdio: 'inherit',
  env,
  shell: process.platform === 'win32',
});

if (result.error) {
  console.error('[with-signing] failed to launch:', result.error.message);
  process.exit(1);
}
process.exit(result.status ?? 1);
