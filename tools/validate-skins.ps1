$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root=(Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$assets=Join-Path $root 'skins'
$packages=@(Get-ChildItem $assets -Filter 'ryuX_*.zip')
if ($packages.Count -ne 23) { throw 'Expected 23 numbered skin packages.' }
$variants=0
foreach ($package in $packages) {
 $zip=[IO.Compression.ZipFile]::OpenRead($package.FullName)
 try {
  $configs=@($zip.Entries | Where-Object Name -eq 'skin.xml')
  if (-not $configs.Count) { throw "No configurations: $($package.Name)" }
  foreach ($config in $configs) {
   if ($config.FullName -ne ($package.BaseName + '/skin.xml')) {
    throw "Skin folder does not match package name: $($package.Name)"
   }
   $reader=[IO.StreamReader]::new($config.Open())
   try { [xml]$xml=$reader.ReadToEnd() } finally { $reader.Dispose() }
   if (-not $xml.root.skin.skin_author) { throw "Missing credit: $($config.FullName)" }
   if ($xml.root.layout.no_label -ne '0' -or [int]$xml.root.skin.font.size -lt 10) {
    throw "Expected readable, live-rendered labels: $($config.FullName)"
   }
   $prefix=$config.FullName.Substring(0,$config.FullName.Length-'skin.xml'.Length)
   foreach ($mode in 'l','s') {
    $layout=$xml.root.layout.("layout_"+$mode)
    $w=[int]$layout.width; $h=[int]$layout.height
    $imageName=if ($mode -eq 'l') {'background_l.png'} else {'background.png'}
    $imageEntry=$zip.GetEntry($prefix+$imageName)
    if (-not $imageEntry) { throw "Missing $prefix$imageName" }
    $stream=$imageEntry.Open()
    try {
     $image=[Drawing.Image]::FromStream($stream)
     try { if ($image.Width -ne ($w*3) -or $image.Height -ne ($h*3)) { throw "Expected 3x background: $prefix$imageName" } }
     finally { $image.Dispose() }
    } finally { $stream.Dispose() }
    foreach ($item in $layout.ChildNodes | Where-Object NodeType -eq 'Element') {
     if ([int]$item.x -lt 0 -or [int]$item.y -lt 0 -or ([int]$item.x+[int]$item.width) -gt $w -or ([int]$item.y+[int]$xml.root.layout.text_height) -gt $h) {
      throw "Out-of-bounds item $($item.Name) in $($config.FullName)"
     }
    }
   }
   $variants++
  }
 } finally { $zip.Dispose() }
}
$catalog=[IO.File]::ReadAllText((Join-Path $root 'skin_download_en.md'))
foreach ($match in [regex]::Matches($catalog,'\]\(\./skins/([^)?]+)(?:\?raw=true)?\)')) {
 if (-not (Test-Path -LiteralPath (Join-Path $assets ([Uri]::UnescapeDataString($match.Groups[1].Value))))) {
  throw "Broken catalog link: $($match.Groups[1].Value)"
 }
}
Write-Output "Validated $($packages.Count) packages and $variants skin variants."
