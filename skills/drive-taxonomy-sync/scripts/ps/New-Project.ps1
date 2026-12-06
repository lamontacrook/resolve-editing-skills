# Create a project folder from the drive's project template.
# Usage: powershell -ExecutionPolicy Bypass -File New-Project.ps1 -Root "E:\" -Parent "01_Clients" -Name "2026-12_Acme_Launch-Film"
param([string]$Root, [Parameter(Mandatory = $true)][string]$Parent, [Parameter(Mandatory = $true)][string]$Name)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Common.ps1')
$Root = Get-MediaRoot $Root

$clean = ($Name -replace '\s+', '-') -replace '[/\\:*?"<>|]', ''
if (-not $clean) { throw 'Empty project name.' }
$parentPath = Join-Rel $Root $Parent.TrimEnd('/', '\')
if (-not (Test-Path -LiteralPath $parentPath -PathType Container)) { throw "Parent folder not found on drive: $Parent" }
$dir = Join-Path $parentPath $clean
if (Test-Path -LiteralPath $dir) { throw "Already exists: $dir" }

$tpl = Join-Rel (Join-Rel $Root '_taxonomy') 'project_template.txt'
$template = if (Test-Path -LiteralPath $tpl) { Read-Lines $tpl } else { $script:DefaultTemplate }
[void](New-Item -ItemType Directory -Path $dir)
foreach ($sub in $template) {
  if (-not $sub -or $sub.StartsWith('#')) { continue }
  [void](New-Item -ItemType Directory -Force -Path (Join-Rel $dir $sub))
}
Write-Host "Created: $dir"
Write-Host ("Folder name to share with collaborators: {0}/{1}" -f $Parent.TrimEnd('/', '\').Replace('\', '/'), $clean)
