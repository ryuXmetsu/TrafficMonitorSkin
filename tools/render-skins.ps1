param([string]$OutputDirectory = (Join-Path $PSScriptRoot '../artifacts/skin-build'))
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression.FileSystem
$utf8=[Text.UTF8Encoding]::new($false)
$designs=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'skin-designs.json') -Raw -Encoding UTF8 | ConvertFrom-Json
if ((Test-Path -LiteralPath $OutputDirectory) -and (Get-ChildItem -LiteralPath $OutputDirectory -Force | Select-Object -First 1)) {
 throw 'Choose an empty output directory.'
}
New-Item -ItemType Directory -Force $OutputDirectory | Out-Null
$packages=Join-Path $OutputDirectory 'packages'
$previews=Join-Path $OutputDirectory 'previews'
New-Item -ItemType Directory -Force $packages,$previews | Out-Null
$labels = @{
 up='Upload'; down='Download'; cpu='CPU'; memory='Memory'; gpu='GPU'; hdd='Disk'
 cpu_temperature='CPU temp'; gpu_temperature='GPU temp'; hdd_temperature='Disk temp'
 main_board_temperature='Board temp'; cpu_freq='CPU clock'; time='Time'; weather='Weather'
 today_traffic='Traffic'; cosutom_item='Plugin'
}
$samples = @{
 up='1.2 MB/s'; down='24.8 MB/s'; cpu='38%'; memory='62%'; gpu='24%'; hdd='17%'
 cpu_temperature='54 C'; gpu_temperature='48 C'; hdd_temperature='37 C'
 main_board_temperature='41 C'; cpu_freq='3.6 GHz'; time='12:45'; weather='Sunny'
 today_traffic='2.4 GB'; cosutom_item='Active'
}
$order = @('up','down','cpu','memory','gpu','hdd','cpu_temperature','gpu_temperature','hdd_temperature','main_board_temperature','cpu_freq','today_traffic','time','weather','cosutom_item')
$overrides = @{
 'Block_Black'=@('101318','1D222A','76E6A2','F4F7F5','A6B8B0','343D44')
 'Block_Dark'=@('24272D','30353D','80C5FF','F0F5FF','B0BBC9','454C57')
 'Block_Light'=@('E9EDF3','FFFFFF','286AB5','172B40','4B6277','CAD4E1')
 'EsnPc_Light'=@('EAF2FC','FFFFFF','2563AA','172B48','49617E','C4D5E9')
 'YuLu_Light'=@('F3EAF9','FFFAFF','8051A8','39234D','6B537A','D9C6E5')
}
function Color([string]$hex) { [Drawing.ColorTranslator]::FromHtml("#$hex") }
function ColorRef([string]$hex) {
 $c=Color $hex
 return [int]$c.R + ([int]$c.G -shl 8) + ([int]$c.B -shl 16)
}
function RoundPath([Drawing.RectangleF]$r, [float]$radius) {
 $p=[Drawing.Drawing2D.GraphicsPath]::new()
 if ($radius -le 0) { $p.AddRectangle($r); return $p }
 $d=[Math]::Min($radius*2,[Math]::Min($r.Width,$r.Height))
 $p.AddArc($r.X,$r.Y,$d,$d,180,90)
 $p.AddArc($r.Right-$d,$r.Y,$d,$d,270,90)
 $p.AddArc($r.Right-$d,$r.Bottom-$d,$d,$d,0,90)
 $p.AddArc($r.X,$r.Bottom-$d,$d,$d,90,90)
 $p.CloseFigure()
 return $p
}
function FillRound($g, $hex, $x, $y, $w, $h, $radius) {
 $p=RoundPath ([Drawing.RectangleF]::new($x,$y,$w,$h)) $radius
 $b=[Drawing.SolidBrush]::new((Color $hex))
 try { $g.FillPath($b,$p) } finally { $b.Dispose(); $p.Dispose() }
}
function DrawText($g, $text, $hex, $font, $x, $y, $w, $h, $align) {
 $b=[Drawing.SolidBrush]::new((Color $hex))
 $f=[Drawing.StringFormat]::new()
 $f.LineAlignment=[Drawing.StringAlignment]::Center
 $f.Alignment=[Drawing.StringAlignment]::$align
 $f.FormatFlags=[Drawing.StringFormatFlags]::NoWrap
 try { $g.DrawString($text,$font,$b,[Drawing.RectangleF]::new($x,$y,$w,$h),$f) }
 finally { $b.Dispose(); $f.Dispose() }
}
function Layout([string[]]$items, [string]$style) {
 $cols=if ($style -in 'stack','rail') {1} elseif ($style -eq 'soft' -and $items.Count -le 2) {1} else { [Math]::Min(2,$items.Count) }
 if ($cols -lt 1) { $cols=1 }
 $cw=174; $ch=30; $gap=5; $pad=9; $top=31
 $rows=[Math]::Ceiling($items.Count / $cols)
 $w=2*$pad+$cols*$cw+($cols-1)*$gap
 $h=$top+$rows*$ch+([Math]::Max(0,$rows-1))*$gap+$pad
 $cells=@()
 for ($i=0;$i -lt $items.Count;$i++) {
   $x=$pad+($i % $cols)*($cw+$gap)
   $y=$top+[Math]::Floor($i/$cols)*($ch+$gap)
   $cells+=@{key=$items[$i]; x=[int]$x; y=[int]$y; w=$cw; h=$ch}
 }
 return @{w=[int]$w; h=[int]$h; cells=$cells}
}
function Render($layout, $palette, $style, $title, $file, $samplesOn) {
 $bg,$panel,$accent,$fg,$muted,$border=$palette
 # Render at 3x the logical size so the background stays smooth on high-DPI displays.
 $scale=3
 $bmp=[Drawing.Bitmap]::new(($layout.w*$scale),($layout.h*$scale),[Drawing.Imaging.PixelFormat]::Format32bppArgb)
 $g=[Drawing.Graphics]::FromImage($bmp)
 $g.ScaleTransform($scale,$scale)
 $g.SmoothingMode=[Drawing.Drawing2D.SmoothingMode]::AntiAlias
 $g.TextRenderingHint=[Drawing.Text.TextRenderingHint]::AntiAliasGridFit
 $labelFont=[Drawing.Font]::new('Segoe UI',8,[Drawing.FontStyle]::Regular)
 $titleFont=[Drawing.Font]::new('Segoe UI Semibold',8,[Drawing.FontStyle]::Regular)
 $valueFont=[Drawing.Font]::new('Segoe UI',10,[Drawing.FontStyle]::Regular)
 try {
  $g.Clear([Drawing.Color]::Transparent)
  $radius=if ($style -in 'capsule','soft') {13} elseif ($style -eq 'grid') {4} else {7}
  FillRound $g $border 0 0 $layout.w $layout.h $radius
  FillRound $g $bg 1 1 ($layout.w-2) ($layout.h-2) ($radius-1)
  if ($style -eq 'rail') {
   FillRound $g $accent 6 7 4 ($layout.h-14) 2
  } elseif ($style -eq 'circuit') {
   FillRound $g $accent 9 9 9 9 2
   FillRound $g $border 21 12 13 2 1
   FillRound $g $border ($layout.w-48) 14 30 2 1
   FillRound $g $accent ($layout.w-18) 12 5 5 2
  } elseif ($style -eq 'capsule') {
   FillRound $g $accent 8 9 16 9 5
   FillRound $g $border ($layout.w-38) 13 24 2 1
  } elseif ($style -eq 'grid') {
   FillRound $g $accent 9 9 8 9 1
   FillRound $g $accent 19 9 5 9 1
  } elseif ($style -eq 'stack') {
   FillRound $g $accent 10 7 3 19 1
  } else {
   FillRound $g $accent 9 10 10 7 3
  }
  # Header decoration contains no rasterized text.
  FillRound $g $border 37 14 ($layout.w-54) 2 1
  FillRound $g $accent 37 13 ([Math]::Min(44,$layout.w-54)) 3 1
  foreach ($cell in $layout.cells) {
   $r=if ($style -eq 'capsule') {14} elseif ($style -eq 'soft') {8} elseif ($style -eq 'grid') {1} else {4}
   FillRound $g $panel $cell.x $cell.y $cell.w $cell.h $r
   if ($style -in 'rail','circuit') { FillRound $g $accent ($cell.x+3) ($cell.y+7) 2 16 1 }
   if ($style -eq 'stack') { FillRound $g $border ($cell.x+5) ($cell.y+5) 3 20 1 }
   if ($style -eq 'grid') { FillRound $g $accent ($cell.x+1) ($cell.y+1) 3 3 0 }
   if ($style -eq 'soft') { FillRound $g $border ($cell.x+5) ($cell.y+23) 64 1 0 }
   $label=if ($labels.ContainsKey($cell.key)) {$labels[$cell.key]} else {'Plugin'}
   $isPlugin=$cell.key -in 'time','weather','cosutom_item'
   if ($samplesOn) {
    $value=if ($samples.ContainsKey($cell.key)) {$samples[$cell.key]} else {'Active'}
    if ($isPlugin) { DrawText $g ($label+': '+$value) $fg $valueFont ($cell.x+8) $cell.y 158 $cell.h Far }
    else {
     DrawText $g ($label+': ') $fg $valueFont ($cell.x+8) $cell.y 158 $cell.h Near
     DrawText $g $value $fg $valueFont ($cell.x+8) $cell.y 158 $cell.h Far
    }
   }
  }
  $bmp.Save($file,[Drawing.Imaging.ImageFormat]::Png)
 } finally { $valueFont.Dispose(); $titleFont.Dispose(); $labelFont.Dispose(); $g.Dispose(); $bmp.Dispose() }
}
function EscapeXml([string]$s) { [Security.SecurityElement]::Escape($s) }
function WriteXml($path, $large, $small, $palette, $author, $pluginMap, $pw, $ph, $sy) {
 $fg=ColorRef $palette[3]
 $builder=[Text.StringBuilder]::new()
 [void]$builder.AppendLine('<?xml version="1.0" encoding="utf-8"?>')
 [void]$builder.AppendLine('<root><skin>')
 [void]$builder.AppendLine("<text_color>$fg,$fg,$fg,$fg,$fg,$fg,$fg,$fg,$fg</text_color>")
 [void]$builder.AppendLine('<specify_each_item_color>0</specify_each_item_color>')
 [void]$builder.AppendLine("<skin_author>$(EscapeXml $author)</skin_author>")
 [void]$builder.AppendLine('<font name="Segoe UI" size="10" style="0"/><display_text>')
 foreach ($key in $order) { [void]$builder.AppendLine("<$key>$(EscapeXml $labels[$key]): </$key>") }
 [void]$builder.AppendLine('</display_text></skin>')
 if ($pluginMap.Count) {
  [void]$builder.AppendLine('<plugin_map>')
  foreach ($key in $pluginMap.Keys) { [void]$builder.AppendLine("<$key>$(EscapeXml $pluginMap[$key])</$key>") }
  [void]$builder.AppendLine('</plugin_map>')
 }
 [void]$builder.AppendLine('<layout text_height="30" no_label="0">')
 foreach ($pair in @(@('layout_l',$large),@('layout_s',$small))) {
  $tag=$pair[0]; $layout=$pair[1]
  [void]$builder.AppendLine("<$tag width=`"$($layout.w)`" height=`"$($layout.h)`">")
  foreach ($cell in $layout.cells) {
   $plugin=$cell.key -in 'time','weather','cosutom_item'
   $x=$cell.x+8
   $width=158
   [void]$builder.AppendLine("<$($cell.key) x=`"$x`" y=`"$($cell.y)`" width=`"$width`" align=`"3`" show=`"1`"/>")
  }
  [void]$builder.AppendLine("</$tag>")
 }
 [void]$builder.AppendLine('</layout>')
 [void]$builder.AppendLine("<preview width=`"$pw`" height=`"$ph`"><l x=`"0`" y=`"0`"/><s x=`"0`" y=`"$sy`"/></preview></root>")
 [IO.File]::WriteAllText($path,$builder.ToString(),$utf8)
}

foreach ($group in $designs | Group-Object package) {
 $packageDir=Join-Path $packages ($group.Name+'-source')
 New-Item -ItemType Directory -Force $packageDir | Out-Null
 foreach ($design in $group.Group) {
  $map=[ordered]@{}
  foreach ($property in $design.pluginMap.PSObject.Properties) { $map[$property.Name]=[string]$property.Value }
  $dir=Join-Path $packageDir $design.variant
  New-Item -ItemType Directory -Force $dir | Out-Null
  $large=Layout @($design.large) $design.style
  $small=Layout @($design.small) $design.style
  Render $large $design.colors $design.style $design.title (Join-Path $dir 'background_l.png') $false
  Render $small $design.colors $design.style $design.title (Join-Path $dir 'background.png') $false
  $pw=[Math]::Max($large.w,$small.w); $sy=$large.h+8; $ph=$sy+$small.h
  WriteXml (Join-Path $dir 'skin.xml') $large $small $design.colors $design.author $map $pw $ph $sy
  $lp=Join-Path $previews ($design.variant+'-large.png')
  $sp=Join-Path $previews ($design.variant+'-small.png')
  Render $large $design.colors $design.style $design.title $lp $true
  Render $small $design.colors $design.style $design.title $sp $true
  $preview=[Drawing.Bitmap]::new(($pw*3),($ph*3),[Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g=[Drawing.Graphics]::FromImage($preview)
  try {
   $g.Clear([Drawing.Color]::Transparent)
   $a=[Drawing.Image]::FromFile($lp); $b=[Drawing.Image]::FromFile($sp)
   try { $g.DrawImageUnscaled($a,0,0); $g.DrawImageUnscaled($b,0,($sy*3)) } finally { $a.Dispose(); $b.Dispose() }
   $preview.Save((Join-Path $previews ($design.variant+'.png')),[Drawing.Imaging.ImageFormat]::Png)
  } finally { $g.Dispose(); $preview.Dispose() }
  [IO.Compression.ZipFile]::CreateFromDirectory($dir,(Join-Path $packages ($design.variant+'.zip')),[IO.Compression.CompressionLevel]::Optimal,$true,[Text.UTF8Encoding]::new($false))
 }
 [IO.Compression.ZipFile]::CreateFromDirectory($packageDir,(Join-Path $packages ($group.Name+'-english.zip')),[IO.Compression.CompressionLevel]::Optimal,$false,[Text.UTF8Encoding]::new($false))
}
Write-Output "Rendered $($designs.Count) variants to $OutputDirectory"
