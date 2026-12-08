# Check your copy of a project's media against a collaborator's manifest. Changes nothing.
# Usage: powershell -ExecutionPolicy Bypass -File Test-Project.ps1 -Manifest "C:\...\manifest.tsv" -Folders "E:\Clients\Acme","F:\Acme"
# Writes report-, plan- and mappings-<ts> files into <first folder>\_collab\checks\.
# Files are matched by name + size (names compared case-insensitively).
param([Parameter(Mandatory = $true)][string]$Manifest, [Parameter(Mandatory = $true)][string[]]$Folders)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Common.ps1')

$m = Read-Lines (Resolve-Path -LiteralPath $Manifest).ProviderPath
if (-not $m -or -not $m[0].StartsWith('#COLLAB-MANIFEST')) { throw "Not a project manifest: $Manifest" }
$locs = @($Folders | ForEach-Object { Get-AbsDir $_ })
$outDir = Join-Path (Join-Path $locs[0] '_collab') 'checks'; [void](New-Item -ItemType Directory -Force -Path $outDir)

$scope = 'media'; $project = ''; $by = ''; $tls = ''; $hasT = $false; $R = @{}; $F = New-Object System.Collections.Generic.List[object]; $mc = @{}
foreach ($l in $m) {
  $p = $l.Split("`t")
  switch -CaseSensitive ($p[0]) {
    '#scope' { $scope = $p[1] }
    '#project' { $project = $p[1] }
    '#by' { $by = $p[1] }
    '#timelines' { $tls = $p[1]; $hasT = $true }
    'R' { $R[[int]$p[1]] = $p[2] }
    'F' {
      $F.Add([pscustomobject]@{ Ri = [int]$p[1]; Size = [long]$p[2]; Rel = $p[3]; T = ($p.Count -gt 4 -and $p[4] -eq 'T') })
      $k = $p[3].Substring($p[3].LastIndexOf('/') + 1) + '|' + $p[2]
      if ($mc.ContainsKey($k)) { $mc[$k]++ } else { $mc[$k] = 1 }
    }
  }
}

$at = @{}; $cands = @{}; $all = New-Object System.Collections.Generic.List[object]
for ($j = 0; $j -lt $locs.Count; $j++) {
  foreach ($f in (Get-Files $locs[$j] $scope)) {
    $at["$j|$($f.Rel)"] = $f.Size
    $k = $f.Rel.Substring($f.Rel.LastIndexOf('/') + 1) + '|' + $f.Size
    if (-not $cands.ContainsKey($k)) { $cands[$k] = New-Object System.Collections.Generic.List[object] }
    $cands[$k].Add(@($j, $f.Rel)); $all.Add(@($j, $f.Rel))
  }
}

$used = @{}; $place = @{}
$plan = New-Object System.Collections.Generic.List[string]
$ok = 0; $mis = @(); $miss = @(); $conf = @(); $amb = @(); $missT = @(); $missV = @(); $missO = @(); [long]$bytesV = 0
function Seg([string]$rel) { $i = $rel.IndexOf('/'); if ($i -lt 0) { return '' } else { return $rel.Substring(0, $i) } }
foreach ($e in $F) {
  $found = -1
  for ($j = 0; $j -lt $locs.Count; $j++) { if ($at.ContainsKey("$j|$($e.Rel)") -and $at["$j|$($e.Rel)"] -eq $e.Size) { $found = $j; break } }
  if ($found -ge 0) { $ok++; $used["$found|$($e.Rel)"] = 1; $place["$($e.Ri)|$(Seg $e.Rel)|$found"] = 1; continue }
  $k = $e.Rel.Substring($e.Rel.LastIndexOf('/') + 1) + '|' + $e.Size
  if ($mc[$k] -gt 1) { $amb += $e.Rel; continue }
  $done = $false
  if ($cands.ContainsKey($k)) {
    foreach ($c in $cands[$k]) {
      $j = $c[0]; $src = $c[1]
      if ($used.ContainsKey("$j|$src")) { continue }
      $used["$j|$src"] = 1; $done = $true
      if ($at.ContainsKey("$j|$($e.Rel)")) { $conf += "$(Join-Rel $locs[$j] $src)  ->  $($e.Rel)  (that spot holds a different file)"; break }
      $plan.Add("MOVE`t$(Join-Rel $locs[$j] $src)`t$(Join-Rel $locs[$j] $e.Rel)")
      $mis += "$(Join-Rel $locs[$j] $src)  ->  $($e.Rel)"
      $place["$($e.Ri)|$(Seg $e.Rel)|$j"] = 1
      break
    }
  }
  if (-not $done) {
    $miss += $e.Rel
    if ($hasT) {
      if ($e.T) { $missT += $e.Rel }
      elseif (Test-Video $e.Rel) { $missV += "$($e.Rel)  ($(Format-GB $e.Size))"; $bytesV += $e.Size }
      else { $missO += $e.Rel }
    }
  }
}
$extra = @($all | Where-Object { -not $used.ContainsKey("$($_[0])|$($_[1])") } | ForEach-Object { Join-Rel $locs[$_[0]] $_[1] })

# Path mapping suggestions
$maps = @(); $splitWarn = @()
foreach ($ri in ($R.Keys | Sort-Object)) {
  $js = @($place.Keys | Where-Object { $_.StartsWith("$ri|") } | ForEach-Object { [int]($_.Split('|')[2]) } | Sort-Object -Unique)
  if ($js.Count -eq 0) { continue }
  if ($js.Count -eq 1) { $maps += , @($R[$ri], $locs[$js[0]], ''); continue }
  $segs = @($place.Keys | Where-Object { $_.StartsWith("$ri|") } | ForEach-Object { $_.Split('|')[1] } | Sort-Object -Unique)
  foreach ($s in $segs) {
    $sj = @($place.Keys | Where-Object { $_.StartsWith("$ri|$s|") } | ForEach-Object { [int]($_.Split('|')[2]) } | Sort-Object -Unique)
    if ($sj.Count -gt 1) { $splitWarn += "$($R[$ri])/$s"; continue }
    if ($s -eq '') { $maps += , @($R[$ri], $locs[$sj[0]], '(files at the top of the project folder)') }
    else { $rs = if ($R[$ri].Contains('\')) { '\' } else { '/' }; $maps += , @("$($R[$ri])$rs$s", (Join-Rel $locs[$sj[0]] $s), '') }
  }
}

$ts = Get-Stamp
$reportPath = Join-Path $outDir "report-$ts.txt"; $planPath = Join-Path $outDir "plan-$ts.tsv"; $mapPath = Join-Path $outDir "mappings-$ts.txt"
Write-Lines $planPath $plan
$r = New-Object System.Collections.Generic.List[string]
$r.Add("Project media check: $project (manifest by $(if ($by) { $by } else { '?' }))"); $r.Add('================================================')
$r.Add("In place: $ok"); $r.Add("Misplaced, can be moved into place: $($mis.Count)"); $r.Add("Missing (you do not have them): $($miss.Count)")
if ($hasT) {
  $r.Add("  of those, on the timeline ($tls), needed: $($missT.Count)")
  $r.Add("  video NOT on the timeline, ask before requesting: $($missV.Count) ($(Format-GB $bytesV))")
  $r.Add("  other files not on the timeline: $($missO.Count)")
}
$r.Add("Conflicts (not moved): $($conf.Count)"); $r.Add("Ambiguous (same name and size twice in the manifest): $($amb.Count)"); $r.Add("Extra files not in the manifest (left alone): $($extra.Count)")
$sections = [ordered]@{ 'MISPLACED (moves are in the plan file)' = $mis }
if ($hasT) {
  $sections['MISSING, ON THE TIMELINE (needed to open the cut: ask the sender for these)'] = $missT
  $sections['MISSING VIDEO, NOT ON THE TIMELINE (not needed for the cut: ask this person whether they want it before requesting it)'] = $missV
  $sections['MISSING, OTHER FILES NOT ON THE TIMELINE'] = $missO
} else { $sections['MISSING'] = $miss }
$sections['CONFLICTS'] = $conf; $sections['AMBIGUOUS'] = $amb; $sections['EXTRA'] = $extra
$sections['SPLIT ACROSS DRIVES BELOW THIS FOLDER (keep each subfolder on one drive, or map deeper folders by hand)'] = $splitWarn
foreach ($t in $sections.Keys) { $items = @($sections[$t]); if ($items.Count) { $r.Add(''); $r.Add($t); foreach ($x in $items) { $r.Add("  $x") } } }
Write-Lines $reportPath $r

$mp = New-Object System.Collections.Generic.List[string]
$mp.Add('DaVinci Resolve Path Mapping for this project'); $mp.Add('Add one entry per line: collaborator path  ->  your path'); $mp.Add('')
foreach ($x in $maps) { $mp.Add($x[0]); $mp.Add("    ->  $($x[1])$(if ($x[2]) { '   ' + $x[2] })"); $mp.Add('') }
if (-not $maps.Count) { $mp.Add('(nothing found yet, so no mappings)') }
Write-Lines $mapPath $mp

Write-Host "Report:   $reportPath"
Write-Host "Mappings: $mapPath"
Write-Host ("  in place: {0} | misplaced: {1} | missing: {2} | conflicts: {3} | ambiguous: {4} | extra: {5}" -f $ok, $mis.Count, $miss.Count, $conf.Count, $amb.Count, $extra.Count)
if ($hasT) { Write-Host ("  missing, on the timeline (needed): {0} | missing video not on the timeline (ask first): {1} ({2}) | other: {3}" -f $missT.Count, $missV.Count, (Format-GB $bytesV), $missO.Count) }
elseif ($miss.Count) { Write-Host '  note: this manifest does not say what is on the timeline, so ask about every missing video.' }
if ($splitWarn.Count) { Write-Host "  warning: $($splitWarn.Count) subfolder(s) are split across drives; see the report" }
if ($mis.Count) { Write-Host "Move plan: $planPath"; Write-Host "Nothing has been changed. To move the misplaced files after confirming: Invoke-Plan.ps1 -Plan `"$planPath`"" }
else { Write-Host 'Nothing to move.' }
