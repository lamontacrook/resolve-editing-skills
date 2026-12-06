# Build the map from the PRIMARY drive: writes _taxonomy\map.tsv (previous map kept as map-<ts>.tsv).
# Usage: powershell -ExecutionPolicy Bypass -File New-Map.ps1 -Root "E:\" [-Scope media|all] [-By LC]
param([string]$Root, [ValidateSet('media', 'all')][string]$Scope = 'media', [string]$By = '')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Common.ps1')
$Root = Get-MediaRoot $Root
$tax = Join-Rel $Root '_taxonomy'
foreach ($d in @($tax, (Join-Rel $tax 'plans'), (Join-Rel $tax 'undo'))) { [void](New-Item -ItemType Directory -Force -Path $d) }
$tplPath = Join-Rel $tax 'project_template.txt'
if (-not (Test-Path -LiteralPath $tplPath)) { Write-Lines $tplPath $script:DefaultTemplate }

$tree = Get-Tree $Root $Scope
$lines = New-Object System.Collections.Generic.List[string]
$lines.Add("#TAXONOMY-MAP`t1")
$lines.Add("#created`t" + (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ"))
$lines.Add("#by`t$By")
$lines.Add("#scope`t$Scope")
foreach ($t in (Read-Lines $tplPath)) { if ($t -and -not $t.StartsWith('#')) { $lines.Add("T`t$t") } }
foreach ($d in $tree.Dirs) { $lines.Add("D`t$d") }
foreach ($f in $tree.Files) { $lines.Add("F`t$($f.Size)`t$($f.Rel)") }

$out = Join-Rel $tax 'map.tsv'
if (Test-Path -LiteralPath $out) { Copy-Item -LiteralPath $out -Destination (Join-Rel $tax ("map-" + (Get-Stamp) + ".tsv")) }
Write-Lines $out $lines
Write-Host "Map written: $out"
Write-Host ("  {0} folders, {1} files (scope: {2})" -f $tree.Dirs.Count, $tree.Files.Count, $Scope)
Write-Host 'Send this one file to each collaborator. It holds folder names, file names and sizes only, no media.'
