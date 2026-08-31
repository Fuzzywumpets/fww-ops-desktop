# Fuzzywumpets Ops — internal rollout helper.
#
#   irm https://raw.githubusercontent.com/Fuzzywumpets/fww-ops-desktop/master/install.ps1 | iex
#
# Installs the latest SIGNED Fuzzywumpets Ops release on a company machine, per-user
# (no admin). This is an internal deployment convenience for our own staff PCs — the
# same job an MDM/Intune package would do — NOT a way around Windows security. The
# app is Authenticode-signed as "Fuzzywumpets"; run scripts/trust-publisher.ps1 first
# (or see the README) if you want the signature to show as trusted on this machine.
#
# A single individual can equally just download the signed installer from the
# Releases page and double-click it — see the README.

$ErrorActionPreference = 'Stop'
$repo = 'Fuzzywumpets/fww-ops-desktop'

Write-Host "Fetching the latest Fuzzywumpets Ops release..." -ForegroundColor Cyan
$rel   = Invoke-RestMethod "https://api.github.com/repos/$repo/releases/latest" -Headers @{ 'User-Agent' = 'fww-ops-install' }
$asset = $rel.assets | Where-Object { $_.name -like 'Fuzzywumpets-Ops-Setup-*.exe' } | Select-Object -First 1
if (-not $asset) { throw "No installer asset found on the latest release ($($rel.tag_name))." }

$out = Join-Path $env:TEMP $asset.name
Write-Host ("Downloading {0} ({1:N1} MB)..." -f $asset.name, ($asset.size / 1MB)) -ForegroundColor Cyan
Invoke-WebRequest $asset.browser_download_url -OutFile $out -UseBasicParsing

# Show who signed it so the operator can confirm it's ours before installing.
$sig = Get-AuthenticodeSignature $out
Write-Host ("Signature: {0} — {1}" -f $sig.Status, ($sig.SignerCertificate.Subject)) -ForegroundColor DarkCyan

Write-Host "Installing (per-user)..." -ForegroundColor Cyan
$p = Start-Process $out -ArgumentList '/S' -Wait -PassThru
if ($p.ExitCode -ne 0) { throw "Installer exited with code $($p.ExitCode)." }

$exe = Join-Path $env:LOCALAPPDATA 'Programs\fww-ops-desktop\Fuzzywumpets Ops.exe'
Write-Host ("Installed Fuzzywumpets Ops {0}." -f ($rel.tag_name -replace '^v','')) -ForegroundColor Green
if (Test-Path $exe) {
  Write-Host "Launching — sign in with your @fuzzywumpets.com Google account." -ForegroundColor Green
  Start-Process $exe
} else {
  Write-Host "Installed. Find 'Fuzzywumpets Ops' in the Start Menu." -ForegroundColor Green
}
