# One-time setup of a drive: creates _taxonomy\ and a project template.
# Usage: powershell -ExecutionPolicy Bypass -File Init-Drive.ps1 -Root "E:\" [-DefaultLayout]
# Nothing existing is moved, renamed or deleted.
param([string]$Root, [switch]$DefaultLayout)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Common.ps1')
$Root = Get-MediaRoot $Root
$tax = Join-Rel $Root '_taxonomy'

foreach ($d in @($tax, (Join-Rel $tax 'plans'), (Join-Rel $tax 'undo'))) { [void](New-Item -ItemType Directory -Force -Path $d) }
$tpl = Join-Rel $tax 'project_template.txt'
if (-not (Test-Path -LiteralPath $tpl)) {
  Write-Lines $tpl $script:DefaultTemplate
  Write-Host "Wrote default project template: $tpl (edit it to taste)."
} else { Write-Host "Project template already exists: $tpl" }

if ($DefaultLayout) {
  foreach ($d in '00_Admin','01_Clients','02_Projects','03_Assets','04_Archive','99_Inbox') { [void](New-Item -ItemType Directory -Force -Path (Join-Rel $Root $d)) }
  Write-Host 'Created the suggested top-level folders.'
}
Write-Host "Top level of ${Root}:"
Get-ChildItem -LiteralPath ($Root + [IO.Path]::DirectorySeparatorChar) -Force | Where-Object { $_.Name -ne '_taxonomy' -and -not $_.Name.StartsWith('.') } | ForEach-Object { Write-Host "  $($_.Name)" }
