# Copy a folder (e.g. footage) and verify every file by checksum.
# Usage: powershell -ExecutionPolicy Bypass -File Copy-Verified.ps1 -Source "D:\card" -Dest "E:\01_Clients\...\02_Footage\A001"
param([Parameter(Mandatory = $true)][string]$Source, [Parameter(Mandatory = $true)][string]$Dest)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $Source -PathType Container)) { throw "Source not found: $Source" }
[void](New-Item -ItemType Directory -Force -Path $Dest)
$Source = (Resolve-Path -LiteralPath $Source).ProviderPath.TrimEnd('\'); $Dest = (Resolve-Path -LiteralPath $Dest).ProviderPath.TrimEnd('\')

Write-Host "Copying $Source -> $Dest"
robocopy $Source $Dest /E /COPY:DAT /R:2 /W:2 /NP /XF .DS_Store '._*' | Out-Host
if ($LASTEXITCODE -ge 8) { throw "robocopy failed with exit code $LASTEXITCODE" }

Write-Host 'Verifying checksums (this reads every file on both sides)...'
$bad = @(); $n = 0
Get-ChildItem -LiteralPath $Source -Recurse -File -Force | Where-Object { $_.Name -ne '.DS_Store' -and -not $_.Name.StartsWith('._') } | ForEach-Object {
  $rel = $_.FullName.Substring($Source.Length).TrimStart('\')
  $target = Join-Path $Dest $rel
  $n++
  if (-not (Test-Path -LiteralPath $target)) { $bad += "missing: $rel"; return }
  if ((Get-FileHash -LiteralPath $_.FullName -Algorithm MD5).Hash -ne (Get-FileHash -LiteralPath $target -Algorithm MD5).Hash) { $bad += "differs: $rel" }
}
if ($bad.Count) { Write-Host 'MISMATCH:'; $bad | ForEach-Object { Write-Host "  $_" }; exit 2 }
Write-Host "VERIFIED: $n files match."
