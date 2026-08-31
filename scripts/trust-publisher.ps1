# trust-publisher.ps1 — trust the Fuzzywumpets code-signing certificate for the
# CURRENT USER (no admin required).
#
# WHY: Fuzzywumpets Ops is Authenticode-signed, but with an INTERNAL self-signed
# certificate (CN=Fuzzywumpets) rather than one from a public CA. Until we move to a
# CA-issued (OV/EV) certificate, Windows won't chain that signature to a trusted root
# on its own, so it shows as an untrusted publisher. Importing our public cert into
# your CurrentUser Root + TrustedPublisher stores tells Windows "I trust software
# signed by Fuzzywumpets" — after which the app's signature validates cleanly.
#
# This is a deliberate, transparent trust decision for a COMPANY machine running
# COMPANY software. It is NOT a way around Windows security, and it does nothing for
# SmartScreen download reputation (only a public CA cert fixes that). It touches only
# your own user's certificate stores and is fully reversible (see the bottom of this
# file).
#
# Run:
#   powershell -ExecutionPolicy Bypass -File scripts\trust-publisher.ps1
#
# DEPENDS: assets/fuzzywumpets-codesign.cer is the PUBLIC half of the signing cert in
# Doppler (WINDOWS_CSC_LINK). If the signing cert is rotated, re-export the .cer
# (see the README "Signing" section) or this trusts a stale identity.

$ErrorActionPreference = 'Stop'

$cerPath = Join-Path $PSScriptRoot '..\assets\fuzzywumpets-codesign.cer'
if (-not (Test-Path $cerPath)) { throw "Public cert not found at $cerPath" }

$cert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($cerPath)
Write-Host ("Trusting publisher: {0} (thumbprint {1})" -f $cert.Subject, $cert.Thumbprint) -ForegroundColor Cyan

foreach ($storeName in @('Root', 'TrustedPublisher')) {
  $store = New-Object System.Security.Cryptography.X509Certificates.X509Store($storeName, 'CurrentUser')
  $store.Open('ReadWrite')
  $store.Add($cert)
  $store.Close()
  Write-Host ("  added to CurrentUser\{0}" -f $storeName) -ForegroundColor Green
}

Write-Host "Done. Fuzzywumpets-signed apps now validate for your user account." -ForegroundColor Green
Write-Host ""
Write-Host "To undo:" -ForegroundColor DarkGray
Write-Host ("  Get-ChildItem Cert:\CurrentUser\Root, Cert:\CurrentUser\TrustedPublisher | Where-Object Thumbprint -eq '{0}' | Remove-Item" -f $cert.Thumbprint) -ForegroundColor DarkGray
