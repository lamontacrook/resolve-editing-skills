# Carry out a plan from New-ReorderPlan.ps1: create folders and move files WITHIN the drive.
# Never deletes, never overwrites. Writes an undo plan to _taxonomy\undo\.
# Asks for confirmation in a console; when run by an assistant, pass -Confirmed only after the
# user has said yes to the plan.
# Usage: powershell -ExecutionPolicy Bypass -File Invoke-Plan.ps1 -Root "E:\" -Plan "<plan.tsv>" [-Confirmed]
# Undo:  ... Invoke-Plan.ps1 -Root "E:\" -Plan "E:\_taxonomy\undo\undo-<ts>.tsv"
param([string]$Root, [Parameter(Mandatory = $true)][string]$Plan, [switch]$Confirmed)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Common.ps1')
$Root = Get-MediaRoot $Root
if (-not (Test-Path -LiteralPath $Plan)) { throw "Plan not found: $Plan" }
$lines = Read-Lines (Resolve-Path -LiteralPath $Plan).ProviderPath
$nMove = @($lines | Where-Object { $_.StartsWith("MOVE`t") }).Count
$nDir = @($lines | Where-Object { $_.StartsWith("MKDIR`t") }).Count

if (-not $Confirmed) {
  if ([Console]::IsInputRedirected) { throw "Not confirmed. Show the plan to the user and re-run with -Confirmed only after they agree." }
  $a = Read-Host "Move $nMove files and create $nDir folders on $Root? (yes/no)"
  if ($a -notmatch '^(y|yes)$') { Write-Host 'Cancelled. Nothing was changed.'; exit 0 }
}

$tax = Join-Rel $Root '_taxonomy'; [void](New-Item -ItemType Directory -Force -Path (Join-Rel $tax 'undo'))
$undoPath = Join-Rel (Join-Rel $tax 'undo') ("undo-" + (Get-Stamp) + ".tsv")
$undo = New-Object System.Collections.Generic.List[string]
$made = 0; $moved = 0; $failed = 0
foreach ($l in $lines) {
  $p = $l.Split("`t")
  if ($p[0] -eq 'MKDIR') {
    $d = Join-Rel $Root $p[1]
    if (-not (Test-Path -LiteralPath $d)) { [void](New-Item -ItemType Directory -Force -Path $d); $made++ }
  } elseif ($p[0] -eq 'MOVE') {
    $src = Join-Rel $Root $p[1]; $dst = Join-Rel $Root $p[2]
    if (-not (Test-Path -LiteralPath $src)) { Write-Warning "SKIP (source gone): $($p[1])"; $failed++; continue }
    if (Test-Path -LiteralPath $dst) { Write-Warning "SKIP (destination exists): $($p[2])"; $failed++; continue }
    try {
      [void](New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst))
      Move-Item -LiteralPath $src -Destination $dst
      $undo.Insert(0, "MOVE`t$($p[2])`t$($p[1])"); $moved++
    } catch { Write-Warning "FAILED: $($p[1]) -> $($p[2]): $_"; $failed++ }
  }
}
Write-Lines $undoPath $undo
Write-Host "Folders created: $made | files moved: $moved | skipped or failed: $failed"
Write-Host "Undo plan: $undoPath"

$empty = @($undo | ForEach-Object { $s = $_.Split("`t")[2]; $i = $s.LastIndexOf('/'); if ($i -gt 0) { $s.Substring(0, $i) } } |
  Sort-Object -Unique | Where-Object { $d = Join-Rel $Root $_; (Test-Path -LiteralPath $d) -and -not (Get-ChildItem -LiteralPath $d -Force | Select-Object -First 1) })
if ($empty.Count) { Write-Host 'Folders now empty (left in place; remove them yourself if you want):'; $empty | ForEach-Object { Write-Host "  $_" } }
if ($moved -gt 0) { Write-Host 'NEXT: files moved, so projects that used them will show media offline until relinked.' }
if ($failed -gt 0) { exit 3 }
