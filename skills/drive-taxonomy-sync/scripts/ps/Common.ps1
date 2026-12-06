# Shared helpers for the Windows scripts. Dot-sourced; not run directly.
# Works in Windows PowerShell 5.1 and PowerShell 7. Map/plan files are identical in
# format to the macOS/Linux scripts (tab-separated, "/" in paths, UTF-8 without BOM).

$script:MediaExts = @('mov','mp4','m4v','mxf','braw','r3d','ari','arx','crm','mts','m2ts','avi','mkv','mpg','mpeg','dng','cine','nev',
  'wav','aif','aiff','bwf','mp3','m4a','aac','flac',
  'exr','dpx','tif','tiff','jpg','jpeg','png','psd','heic','cr2','cr3','nef','arw','raf',
  'drp','drt','dra','prproj','fcpxml','fcpxmld','xml','edl','aaf','otio','omf','srt')

$script:DefaultTemplate = @('01_Docs','02_Footage','02_Footage/_Proxies','03_Audio','04_Graphics','05_Project-Files','06_Exports','07_Deliverables')
$script:SkipDirs = @('_taxonomy','$RECYCLE.BIN','System Volume Information')
$script:Utf8 = New-Object System.Text.UTF8Encoding $false

function Get-MediaRoot([string]$Root) {
  if (-not $Root) { $Root = $env:MEDIA_ROOT }
  if (-not $Root) {
    $drives = @(Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Root -and $_.Root -notmatch '^C:\\$' -and (Test-Path -LiteralPath $_.Root) } | ForEach-Object { $_.Root })
    if ($drives.Count -eq 0) { throw 'No drives found. Connect the drive or pass -Root "E:\".' }
    if (-not [Console]::IsInputRedirected) {
      Write-Host 'Which drive?'
      for ($i = 0; $i -lt $drives.Count; $i++) { Write-Host ("  {0}) {1}" -f ($i + 1), $drives[$i]) }
      $n = Read-Host 'Number'
      if ($n -notmatch '^\d+$' -or [int]$n -lt 1 -or [int]$n -gt $drives.Count) { throw 'Not a valid choice.' }
      $Root = $drives[[int]$n - 1]
    } else {
      throw ("No drive given. Connected drives: " + ($drives -join ', ') + '. Re-run with -Root "<drive>".')
    }
  }
  if (-not (Test-Path -LiteralPath $Root -PathType Container)) { throw "Drive not found: $Root" }
  $full = (Resolve-Path -LiteralPath $Root).ProviderPath.TrimEnd('\', '/')
  Write-Host "Drive: $full"
  return $full
}

function Join-Rel([string]$Root, [string]$Rel) {
  $sep = [IO.Path]::DirectorySeparatorChar
  return $Root + $sep + $Rel.Replace('/', $sep)
}

function Get-Rel([string]$Root, [string]$Full) {
  return $Full.Substring($Root.Length).TrimStart('\', '/').Replace('\', '/')
}

function Test-Media([string]$Name) {
  $i = $Name.LastIndexOf('.')
  if ($i -lt 0) { return $false }
  return $script:MediaExts -contains $Name.Substring($i + 1).ToLowerInvariant()
}

# Returns @{ Dirs = [string[]] relative; Files = list of @{Size; Rel} }, sorted ordinally.
function Get-Tree([string]$Root, [string]$Scope = 'media') {
  $dirs = New-Object System.Collections.Generic.List[string]
  $files = New-Object System.Collections.Generic.List[object]
  $stack = New-Object System.Collections.Stack
  $stack.Push($Root)
  while ($stack.Count -gt 0) {
    $d = $stack.Pop()
    try { $subs = [IO.Directory]::GetDirectories($d) } catch { $subs = @() }
    foreach ($s in $subs) {
      $n = [IO.Path]::GetFileName($s)
      if ($n.StartsWith('.') -or $script:SkipDirs -contains $n) { continue }
      $dirs.Add((Get-Rel $Root $s)); $stack.Push($s)
    }
    try { $fs = [IO.Directory]::GetFiles($d) } catch { $fs = @() }
    foreach ($f in $fs) {
      $n = [IO.Path]::GetFileName($f)
      if ($n.StartsWith('.')) { continue }
      if ($Scope -ne 'all' -and -not (Test-Media $n)) { continue }
      $files.Add([pscustomobject]@{ Size = (New-Object IO.FileInfo $f).Length; Rel = (Get-Rel $Root $f) })
    }
  }
  $da = $dirs.ToArray(); [Array]::Sort($da, [StringComparer]::Ordinal)
  $fa = @($files | Sort-Object -Property @{ Expression = { $_.Rel } } -CaseSensitive)
  return @{ Dirs = $da; Files = $fa }
}

function Get-Stamp { return (Get-Date).ToUniversalTime().ToString('yyyyMMdd-HHmmss') }

function Write-Lines([string]$Path, $Lines) {
  [IO.File]::WriteAllLines($Path, [string[]]@($Lines), $script:Utf8)
}

function Read-Lines([string]$Path) {
  return @([IO.File]::ReadAllLines($Path) | ForEach-Object { $_.TrimStart([char]0xFEFF).TrimEnd("`r") })
}
