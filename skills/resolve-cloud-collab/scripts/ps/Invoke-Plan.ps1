# Carry out a move plan from Test-Project.ps1. Moves within the same drive only; never deletes
# or overwrites. Saves an undo plan next to the plan.
# Asks for confirmation in a console; when run by an assistant, pass -Confirmed only after the
# user has agreed to the plan.
# Usage: powershell -ExecutionPolicy Bypass -File Invoke-Plan.ps1 -Plan "<plan.tsv>" [-Confirmed]
# Undo:  ... Invoke-Plan.ps1 -Plan "<undo-....tsv>"
param([Parameter(Mandatory = $true)][string]$Plan, [switch]$Confirmed)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Common.ps1')

$planPath = (Resolve-Path -LiteralPath $Plan).ProviderPath
$lines = @(Read-Lines $planPath | Where-Object { $_.StartsWith("MOVE`t") })
if ($lines.Count -eq 0) { Write-Host 'The plan has nothing to move.'; exit 0 }
if (-not $Confirmed) {
  if ([Console]::IsInputRedirected) { throw 'Not confirmed. Show the plan to the user and re-run with -Confirmed only after they agree.' }
  $a = Read-Host "Move $($lines.Count) files as listed in $([IO.Path]::GetFileName($planPath))? (yes/no)"
  if ($a -notmatch '^(y|yes)$') { Write-Host 'Cancelled. Nothing was changed.'; exit 0 }
}

$undo = New-Object System.Collections.Generic.List[string]; $moved = 0; $failed = 0
foreach ($l in $lines) {
  $p = $l.Split("`t"); $src = $p[1]; $dst = $p[2]
  if (-not (Test-Path -LiteralPath $src)) { Write-Warning "SKIP (source gone): $src"; $failed++; continue }
  if (Test-Path -LiteralPath $dst) { Write-Warning "SKIP (destination exists): $dst"; $failed++; continue }
  try {
    [void](New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst))
    Move-Item -LiteralPath $src -Destination $dst
    $undo.Insert(0, "MOVE`t$dst`t$src"); $moved++
  } catch { Write-Warning "FAILED: $src -> ${dst}: $_"; $failed++ }
}
$undoPath = Join-Path (Split-Path -Parent $planPath) ("undo-" + (Get-Stamp) + ".tsv")
Write-Lines $undoPath $undo
Write-Host "Files moved: $moved | skipped or failed: $failed"
Write-Host "Undo plan: $undoPath"
$empty = @($undo | ForEach-Object { Split-Path -Parent ($_.Split("`t")[2]) } | Sort-Object -Unique |
  Where-Object { (Test-Path -LiteralPath $_) -and -not (Get-ChildItem -LiteralPath $_ -Force | Select-Object -First 1) })
if ($empty.Count) { Write-Host 'Folders now empty (left in place; remove them yourself if you want):'; $empty | ForEach-Object { Write-Host "  $_" } }
if ($failed -gt 0) { exit 3 }
