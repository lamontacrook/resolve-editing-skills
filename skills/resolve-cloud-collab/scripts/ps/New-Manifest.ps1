# List a project's media (names, sizes, places) so collaborators can check they have it.
# Usage: powershell -ExecutionPolicy Bypass -File New-Manifest.ps1 -Folders "E:\Clients\Acme","F:\Acme" [-Scope media|all] [-By XX] [-Used list.txt]
# Give more than one folder when the project is split across drives.
# -Used marks the files that are on the shared timeline(s): a text file with one file path per line
# and optional "#timeline<TAB>name" lines (scripts/resolve/timeline_media.py writes one).
# Writes <first folder>\_collab\manifest.tsv (previous one kept with a timestamp).
param([Parameter(Mandatory = $true)][string[]]$Folders, [ValidateSet('media', 'all')][string]$Scope = 'media', [string]$By = '', [string]$Used = '')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Common.ps1')

$roots = @($Folders | ForEach-Object { Get-AbsDir $_ })
$usedSet = @{}; $tlNames = @(); $nUsed = 0; $nT = 0
if ($Used) {
  foreach ($l in (Read-Lines (Resolve-Path -LiteralPath $Used).ProviderPath)) {
    if (-not $l) { continue }
    if ($l.StartsWith('#')) { $p = $l.Split("`t"); if ($p[0] -eq '#timeline' -and $p.Count -gt 1) { $tlNames += $p[1] }; continue }
    $nUsed++; $x = $l.Replace('\', '/')
    foreach ($r in $roots) {
      $rp = $r.Replace('\', '/') + '/'
      if ($x.StartsWith($rp, [StringComparison]::OrdinalIgnoreCase)) { $x = $x.Substring($rp.Length); break }
    }
    $usedSet[$x.ToLowerInvariant()] = 1
  }
}
$outDir = Join-Path $roots[0] '_collab'; [void](New-Item -ItemType Directory -Force -Path $outDir)
$lines = New-Object System.Collections.Generic.List[string]
$lines.Add("#COLLAB-MANIFEST`t1")
$lines.Add("#project`t" + [IO.Path]::GetFileName($roots[0]))
$lines.Add("#created`t" + (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ'))
$lines.Add("#by`t$By")
$lines.Add("#scope`t$Scope")
if ($Used) { $lines.Add("#timelines`t" + $(if ($tlNames.Count) { $tlNames -join '; ' } else { 'shared timeline' })) }
for ($i = 0; $i -lt $roots.Count; $i++) { $lines.Add("R`t$($i + 1)`t$($roots[$i])") }
$n = 0
for ($i = 0; $i -lt $roots.Count; $i++) {
  foreach ($f in (Get-Files $roots[$i] $Scope)) {
    $mark = ''; if ($usedSet.ContainsKey($f.Rel.ToLowerInvariant())) { $mark = "`tT"; $nT++ }
    $lines.Add("F`t$($i + 1)`t$($f.Size)`t$($f.Rel)$mark"); $n++
  }
}
$out = Join-Path $outDir 'manifest.tsv'
if (Test-Path -LiteralPath $out) { Copy-Item -LiteralPath $out -Destination (Join-Path $outDir ("manifest-" + (Get-Stamp) + ".tsv")) }
Write-Lines $out $lines
Write-Host "Manifest written: $out"
Write-Host "  $n files across $($roots.Count) folder(s) (scope: $Scope)"
$roots | ForEach-Object { Write-Host "  folder: $_" }
if ($Used) {
  Write-Host "  on the timeline: $nT of $nUsed listed files marked"
  if ($nT -lt $nUsed) { Write-Host "  warning: $($nUsed - $nT) timeline file(s) are not in these folders (or not media files). Collaborators cannot get them from this manifest." }
}
Write-Host 'Send this file to your collaborators.'
