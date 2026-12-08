# Shared helpers for the Windows scripts. Dot-sourced; not run directly.
# Windows PowerShell 5.1 or PowerShell 7. Files are tab-separated, UTF-8 without BOM,
# with "/" inside relative paths, the same format the macOS/Linux scripts use.

$script:MediaExts = @('mov','mp4','m4v','mxf','braw','r3d','ari','arx','crm','mts','m2ts','avi','mkv','mpg','mpeg','dng','cine','nev',
  'wav','aif','aiff','bwf','mp3','m4a','aac','flac',
  'exr','dpx','tif','tiff','jpg','jpeg','png','psd','heic','cr2','cr3','nef','arw','raf',
  'drp','drt','dra','xml','edl','aaf','otio','fcpxml','srt','cube')
$script:VideoExts = @('mov','mp4','m4v','mxf','braw','r3d','ari','arx','crm','mts','m2ts','avi','mkv','mpg','mpeg','cine','nev')
$script:DefaultTemplate = @('01_Docs','02_Footage','02_Footage/_Proxies','03_Audio','04_Graphics','05_Project-Files','06_Exports','07_Deliverables')
$script:SkipDirs = @('_collab','$RECYCLE.BIN','System Volume Information')
$script:Utf8 = New-Object System.Text.UTF8Encoding $false

function Get-AbsDir([string]$Path) {
  if (-not (Test-Path -LiteralPath $Path -PathType Container)) { throw "Folder not found: $Path" }
  return (Resolve-Path -LiteralPath $Path).ProviderPath.TrimEnd('\', '/')
}

function Test-Media([string]$Name) {
  $i = $Name.LastIndexOf('.')
  if ($i -lt 0) { return $false }
  return $script:MediaExts -contains $Name.Substring($i + 1).ToLowerInvariant()
}

function Test-Video([string]$Name) {
  $i = $Name.LastIndexOf('.')
  if ($i -lt 0) { return $false }
  return $script:VideoExts -contains $Name.Substring($i + 1).ToLowerInvariant()
}

function Format-GB([long]$Bytes) {
  return ($Bytes / 1000000000).ToString('0.0', [Globalization.CultureInfo]::InvariantCulture) + ' GB'
}

# Files under $Dir as objects { Size; Rel } with Rel relative to $Dir using "/".
function Get-Files([string]$Dir, [string]$Scope = 'media') {
  $files = New-Object System.Collections.Generic.List[object]
  $stack = New-Object System.Collections.Stack
  $stack.Push($Dir)
  while ($stack.Count -gt 0) {
    $d = $stack.Pop()
    try { $subs = [IO.Directory]::GetDirectories($d) } catch { $subs = @() }
    foreach ($s in $subs) {
      $n = [IO.Path]::GetFileName($s)
      if ($n.StartsWith('.') -or $script:SkipDirs -contains $n) { continue }
      $stack.Push($s)
    }
    try { $fs = [IO.Directory]::GetFiles($d) } catch { $fs = @() }
    foreach ($f in $fs) {
      $n = [IO.Path]::GetFileName($f)
      if ($n.StartsWith('.')) { continue }
      if ($Scope -ne 'all' -and -not (Test-Media $n)) { continue }
      $rel = $f.Substring($Dir.Length).TrimStart('\', '/').Replace('\', '/')
      $files.Add([pscustomobject]@{ Size = (New-Object IO.FileInfo $f).Length; Rel = $rel })
    }
  }
  return @($files | Sort-Object -Property Rel -CaseSensitive)
}

function Join-Rel([string]$Root, [string]$Rel) {
  $sep = [IO.Path]::DirectorySeparatorChar
  return $Root + $sep + $Rel.Replace('/', $sep)
}

function Get-Stamp { return (Get-Date).ToUniversalTime().ToString('yyyyMMdd-HHmmss') }

function Write-Lines([string]$Path, $Lines) {
  [IO.File]::WriteAllLines($Path, [string[]]@($Lines), $script:Utf8)
}

function Read-Lines([string]$Path) {
  return @([IO.File]::ReadAllLines($Path) | ForEach-Object { $_.TrimStart([char]0xFEFF).TrimEnd("`r") })
}
