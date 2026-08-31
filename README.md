# Fuzzywumpets Ops — Desktop

A thin Electron desktop shell around **https://ops.fuzzyreporting.com/** — the
unified Fuzzywumpets order-management + employee-comms app. Built to mirror
`fww-b2b-admin-desktop` / `fww-shipping-desktop`.

## What it does

- Opens Fuzzywumpets Ops in its own window with a green **Ops** app icon (desktop +
  Start-menu shortcut, system-tray icon).
- **Authentication:** the window uses a persistent session partition
  (`persist:fwwops`), so the Cloudflare Access / **Sign in with Google** flow runs
  once and the session survives restarts. OAuth popups open in-app; all other
  links open in your default browser. Auth-gated PDFs (labels / packing slips)
  open in their own in-app window (they share the session).
- **Auto-update on open:** on every launch it checks GitHub Releases, downloads
  any new version in the background, and offers to restart (and installs on quit
  regardless). Powered by `electron-updater`.

## Develop

```bash
npm install
npm start          # runs the app pointed at the live ops app (dev: no auto-update)
```

## Icons

The icon is generated, not hand-drawn:

```bash
npm run icons      # regenerates assets/icon*.png + assets/icon.ico (green "Ops" square)
```

## Release (triggers auto-update for everyone)

CI builds the Windows NSIS installer and publishes a GitHub Release whenever a
`v*` tag is pushed — **build via CI, not locally** (electron-builder's winCodeSign
extraction needs symlink-create privilege that this Windows box lacks):

```bash
# bump "version" in package.json first, then:
git tag v1.0.0
git push origin v1.0.0
```

GitHub Actions (`.github/workflows/build.yml`) builds on `windows-latest`, **signs**
the installer when the repo has `WINDOWS_CSC_LINK` / `WINDOWS_CSC_KEY_PASSWORD`
secrets, and attaches `*.exe` + `latest.yml` to the release. Installed apps pick the
update up on their next launch.

**Test build without touching the fleet.** Run the workflow via
**Actions → Build & Release → Run workflow** (`workflow_dispatch`). It builds and
signs the installer and uploads it as a run artifact, but does **not** create a
Release (that step is gated on a `v*` tag), so no installed client auto-updates. Use
this to hand out a build for testing before tagging the real release.

## Install

The installer is Authenticode-**signed** as `Fuzzywumpets` and installs per-user (no
admin), then auto-updates itself.

**Individual — download and double-click.** Grab the latest
`Fuzzywumpets-Ops-Setup-x.y.z.exe` from the
[Releases page](https://github.com/Fuzzywumpets/fww-ops-desktop/releases) and run it.
Sign in with your `@fuzzywumpets.com` Google account.

> **SmartScreen note (honest version).** The app is signed with our **internal**
> certificate, not (yet) a public CA one, so a *downloaded* copy may still show a
> SmartScreen "unknown publisher" prompt the first time. That's expected until we move
> to a CA-issued cert (see [Signing](#signing)). To make the signature validate on a
> company machine, run `scripts\trust-publisher.ps1` once (no admin). We do **not** ask
> you to disable SmartScreen or make "Run anyway" your standard install step.

**Fleet rollout (staff PCs).** For deploying to a company machine, the internal helper
does the download + per-user install in one line — the same job an MDM/Intune package
does, for our own machines:

```powershell
irm https://raw.githubusercontent.com/Fuzzywumpets/fww-ops-desktop/master/install.ps1 | iex
```

Optionally trust our publisher cert first, so the signature validates (no admin):

```powershell
powershell -ExecutionPolicy Bypass -File scripts\trust-publisher.ps1
```

## Signing

Windows builds are code-signed via `electron-builder`, driven by two env vars that
`scripts/with-signing.mjs` maps from our Doppler-namespaced secrets:

| electron-builder | Doppler / CI secret (`fww-shared/prd`) |
| --- | --- |
| `CSC_LINK` | `WINDOWS_CSC_LINK` (base64 PFX) |
| `CSC_KEY_PASSWORD` | `WINDOWS_CSC_KEY_PASSWORD` |

Build a signed installer locally:

```bash
doppler run -p fww-shared -c prd -- npm run dist
```

With no cert in the environment the build is **unsigned** (it does not fail). CI signs
automatically once the matching repo secrets (`WINDOWS_CSC_LINK` /
`WINDOWS_CSC_KEY_PASSWORD`) are set.

**The current cert is internal/self-signed** (`CN=Fuzzywumpets`). It provides a real
publisher identity, tamper-evidence, and keeps the auto-updater's signature check
working — but it does **not** clear SmartScreen download reputation. Only a publicly
trusted **OV/EV** certificate does. Moving to one is a drop-in: replace the two Doppler
values with the CA-issued PFX + password — no code change. After any cert rotation,
re-export the public half used by `trust-publisher.ps1`:

```powershell
$b64 = doppler secrets get WINDOWS_CSC_LINK --plain -p fww-shared -c prd
$pw  = doppler secrets get WINDOWS_CSC_KEY_PASSWORD --plain -p fww-shared -c prd
[IO.File]::WriteAllBytes("$env:TEMP\c.pfx", [Convert]::FromBase64String($b64))
$c = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2("$env:TEMP\c.pfx", $pw)
[IO.File]::WriteAllBytes("assets\fuzzywumpets-codesign.cer", $c.Export('Cert'))
[IO.File]::Delete("$env:TEMP\c.pfx")
```
