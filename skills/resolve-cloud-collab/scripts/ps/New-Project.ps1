# Create a project folder with the standard subfolders.
# Usage: powershell -ExecutionPolicy Bypass -File New-Project.ps1 -Parent "E:\Clients" -Name "2026-12_Acme_Launch Film" [-Template template.txt]
param([Parameter(Mandatory = $true)][string]$Parent, [Parameter(Mandatory = $true)][string]$Name, [string]$Template)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Common.ps1')

$parentPath = Get-AbsDir $Parent
$clean = ($Name -replace '\s+', '-') -replace '[/\\:*?"<>|]', ''
if (-not $clean) { throw 'Empty project name.' }
$dir = Join-Path $parentPath $clean
if (Test-Path -LiteralPath $dir) { throw "Already exists: $dir" }

$tpl = if ($Template) { Read-Lines (Resolve-Path -LiteralPath $Template).ProviderPath } else { $script:DefaultTemplate }
[void](New-Item -ItemType Directory -Force -Path (Join-Path $dir '_collab'))
Write-Lines (Join-Rel (Join-Path $dir '_collab') 'template.txt') $tpl
foreach ($sub in $tpl) {
  if (-not $sub -or $sub.StartsWith('#')) { continue }
  [void](New-Item -ItemType Directory -Force -Path (Join-Rel $dir $sub))
}
Write-Host "Created: $dir"
Write-Host "Project folder name to share: $clean"
