# Compare a SECONDARY drive against the primary's map. Changes nothing on the drive.
# Usage: powershell -ExecutionPolicy Bypass -File New-ReorderPlan.ps1 -Root "E:\" [-Map "C:\path\map.tsv"]
# Writes plan-<ts>.tsv, report-<ts>.txt and relink-<ts>.tsv into <drive>\_taxonomy\plans\.
# Files are matched by file name + size (names compared case-insensitively).
param([string]$Root, [string]$Map)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Common.ps1')
$Root = Get-MediaRoot $Root
$tax = Join-Rel $Root '_taxonomy'
foreach ($d in @($tax, (Join-Rel $tax 'plans'), (Join-Rel $tax 'undo'))) { [void](New-Item -ItemType Directory -Force -Path $d) }
$local = Join-Rel $tax 'map.tsv'
if (-not $Map) { $Map = $local }
if (-not (Test-Path -LiteralPath $Map)) { throw "No map found at $Map. Get map.tsv from the primary drive's owner." }
$mapLines = Read-Lines (Resolve-Path -LiteralPath $Map).ProviderPath
if (-not $mapLines -or -not $mapLines[0].StartsWith('#TAXONOMY-MAP')) { throw "Not a taxonomy map: $Map" }
if ((Resolve-Path -LiteralPath $Map).ProviderPath -ne $local) {
  if (Test-Path -LiteralPath $local) { Copy-Item -LiteralPath $local -Destination (Join-Rel $tax ("map-" + (Get-Stamp) + ".tsv")) }
  Write-Lines $local $mapLines
}

$scope = 'media'; $tpl = @(); $mapDirs = @()
$mcount = @{}; $mpath = @{}; $mfiles = New-Object System.Collections.Generic.List[object]
foreach ($l in $mapLines) {
  $p = $l.Split("`t")
  switch ($p[0]) {
    '#scope' { $scope = $p[1] }
    'T' { $tpl += $p[1] }
    'D' { $mapDirs += $p[1] }
    'F' {
      $name = $p[2].Substring($p[2].LastIndexOf('/') + 1); $k = "$name|$($p[1])"
      if ($mcount.ContainsKey($k)) { $mcount[$k]++ } else { $mcount[$k] = 1 }
      $mpath[$k] = $p[2]; $mfiles.Add(@($k, $p[2]))
    }
  }
}
if ($tpl.Count) { Write-Lines (Join-Rel $tax 'project_template.txt') $tpl }

$tree = Get-Tree $Root $scope
$haveDir = @{}; foreach ($d in $tree.Dirs) { $haveDir[$d] = 1 }
$occupied = @{}; $cands = @{}; $order = New-Object System.Collections.Generic.List[string]
foreach ($f in $tree.Files) {
  $name = $f.Rel.Substring($f.Rel.LastIndexOf('/') + 1); $k = "$name|$($f.Size)"
  $occupied[$f.Rel] = $k
  if (-not $cands.ContainsKey($k)) { $cands[$k] = New-Object System.Collections.Generic.List[string]; $order.Add($k) }
  $cands[$k].Add($f.Rel)
}

$plan = New-Object System.Collections.Generic.List[string]; $relink = New-Object System.Collections.Generic.List[string]
$conflict = @(); $amb = @(); $dup = @(); $unmapped = @(); $missing = @(); $same = 0; $mv = 0; $mk = 0
foreach ($d in $mapDirs) { if (-not $haveDir.ContainsKey($d)) { $plan.Add("MKDIR`t$d"); $mk++ } }
foreach ($k in $order) {
  $c = $cands[$k]
  if (-not $mcount.ContainsKey($k)) { $unmapped += $c; continue }
  if ($mcount[$k] -gt 1) { $amb += $c; continue }
  $dst = $mpath[$k]
  if ($c -contains $dst) { $same++; $dup += @($c | Where-Object { $_ -ne $dst }); $relink.Add("$dst`t$dst"); continue }
  if ($occupied.ContainsKey($dst)) {
    $conflict += "$($c[0])  ->  $dst  (destination holds a different file)"
    $dup += @($c | Select-Object -Skip 1); $relink.Add("$dst`t$($c[0])"); continue
  }
  $plan.Add("MOVE`t$($c[0])`t$dst"); $mv++; $relink.Add("$dst`t$($c[0])")
  $dup += @($c | Select-Object -Skip 1)
}
foreach ($m in $mfiles) { if (-not $cands.ContainsKey($m[0])) { $missing += $m[1] } }

$ts = Get-Stamp; $pd = Join-Rel $tax 'plans'
$planPath = Join-Rel $pd "plan-$ts.tsv"; $reportPath = Join-Rel $pd "report-$ts.txt"; $relinkPath = Join-Rel $pd "relink-$ts.tsv"
Write-Lines $planPath $plan; Write-Lines $relinkPath $relink

$r = New-Object System.Collections.Generic.List[string]
$r.Add('Reorder report'); $r.Add('==============')
$r.Add("Already in place: $same"); $r.Add("To move: $mv"); $r.Add("Folders to create: $mk")
$r.Add("Conflicts (not moved): $($conflict.Count)"); $r.Add("Ambiguous (same name+size twice in map, not moved): $($amb.Count)")
$r.Add("Extra copies on this drive (left alone): $($dup.Count)"); $r.Add("On this drive but not in the map (left alone): $($unmapped.Count)")
$r.Add("In the map but not on this drive: $($missing.Count)")
$sections = [ordered]@{
  'CONFLICTS' = $conflict; 'AMBIGUOUS' = $amb; 'EXTRA COPIES' = $dup; 'NOT IN MAP' = $unmapped
  'NOT ON THIS DRIVE (media you do not have)' = $missing
}
foreach ($title in $sections.Keys) {
  $items = @($sections[$title])
  if ($items.Count) { $r.Add(''); $r.Add($title); foreach ($x in $items) { $r.Add("  $x") } }
}
Write-Lines $reportPath $r

Write-Host "Plan:   $planPath"
Write-Host "Report: $reportPath"
Write-Host "Relink table: $relinkPath"
Write-Host "  already in place: $same | to move: $mv | folders to create: $mk"
Write-Host ("  conflicts: {0} | ambiguous: {1} | extra copies: {2} | not in map: {3} | not on this drive: {4}" -f $conflict.Count, $amb.Count, $dup.Count, $unmapped.Count, $missing.Count)
Write-Host "Nothing has been changed. To carry out the plan (after confirming): Invoke-Plan.ps1 -Plan `"$planPath`""
