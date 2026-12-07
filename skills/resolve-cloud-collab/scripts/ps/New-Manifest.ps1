# List a project's media (names, sizes, places) so collaborators can check they have it.
# Usage: powershell -ExecutionPolicy Bypass -File New-Manifest.ps1 -Folders "E:\Clients\Acme","F:\Acme" [-Scope media|all] [-By XX]
# Give more than one folder when the project is split across drives.
# Writes <first folder>\_collab\manifest.tsv (previous one kept with a timestamp).
param([Parameter(Mandatory = $true)][string[]]$Folders, [ValidateSet('media', 'all')][string]$Scope = 'media', [string]$By = '')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Common.ps1')

$roots = @($Folders | ForEach-Object { Get-AbsDir $_ })
$outDir = Join-Path $roots[0] '_collab'; [void](New-Item -ItemType Directory -Force -Path $outDir)
$lines = New-Object System.Collections.Generic.List[string]
$lines.Add("#COLLAB-MANIFEST`t1")
$lines.Add("#project`t" + [IO.Path]::GetFileName($roots[0]))
$lines.Add("#created`t" + (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ'))
$lines.Add("#by`t$By")
$lines.Add("#scope`t$Scope")
for ($i = 0; $i -lt $roots.Count; $i++) { $lines.Add("R`t$($i + 1)`t$($roots[$i])") }
$n = 0
for ($i = 0; $i -lt $roots.Count; $i++) {
  foreach ($f in (Get-Files $roots[$i] $Scope)) { $lines.Add("F`t$($i + 1)`t$($f.Size)`t$($f.Rel)"); $n++ }
}
$out = Join-Path $outDir 'manifest.tsv'
if (Test-Path -LiteralPath $out) { Copy-Item -LiteralPath $out -Destination (Join-Path $outDir ("manifest-" + (Get-Stamp) + ".tsv")) }
Write-Lines $out $lines
Write-Host "Manifest written: $out"
Write-Host "  $n files across $($roots.Count) folder(s) (scope: $Scope)"
$roots | ForEach-Object { Write-Host "  folder: $_" }
Write-Host 'Send this file to your collaborators.'
