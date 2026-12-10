param(
  [string]$Src = "assets\logo.png",
  [string]$Out = "assets\zerohex.ico"
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$srcPath = (Resolve-Path $Src).Path
$outPath = [IO.Path]::GetFullPath($Out)

$srcBytes = [IO.File]::ReadAllBytes($srcPath)
$srcMs = New-Object IO.MemoryStream
$srcMs.Write($srcBytes, 0, $srcBytes.Length)
$srcMs.Position = 0
$img = [Drawing.Bitmap]::FromStream($srcMs)
$w = [int]$img.Width
$h = [int]$img.Height
Write-Output ("source: " + $w + "x" + $h + " file=" + $srcPath)
$bmp = [Drawing.Bitmap]::new($w, $h, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [Drawing.Graphics]::FromImage($bmp)
$g.CompositingMode = [Drawing.Drawing2D.CompositingMode]::SourceCopy
$g.DrawImage($img, 0, 0, $w, $h)
$g.Dispose()
$img.Dispose()
$srcMs.Dispose()

# Flood fill from the four corners: white margin outside the rounded frame becomes transparent.
$stack = New-Object "System.Collections.Generic.Stack[System.Drawing.Point]"
$seeds = @(
  (New-Object Drawing.Point 0, 0),
  (New-Object Drawing.Point ($w - 1), 0),
  (New-Object Drawing.Point 0, ($h - 1)),
  (New-Object Drawing.Point ($w - 1), ($h - 1))
)
foreach ($s in $seeds) { $stack.Push($s) }
$clear = [Drawing.Color]::FromArgb(0, 255, 255, 255)
while ($stack.Count -gt 0) {
  $pt = $stack.Pop()
  $x = $pt.X
  $y = $pt.Y
  if ($x -lt 0 -or $y -lt 0 -or $x -ge $w -or $y -ge $h) { continue }
  $c = $bmp.GetPixel($x, $y)
  if ($c.A -eq 0) { continue }
  if ($c.R -lt 210 -or $c.G -lt 210 -or $c.B -lt 210) { continue }
  $bmp.SetPixel($x, $y, $clear)
  $stack.Push((New-Object Drawing.Point ($x + 1), $y))
  $stack.Push((New-Object Drawing.Point ($x - 1), $y))
  $stack.Push((New-Object Drawing.Point $x, ($y + 1)))
  $stack.Push((New-Object Drawing.Point $x, ($y - 1)))
}

$sizes = @(16, 20, 24, 32, 40, 48, 64, 128, 256)
$images = New-Object "System.Collections.Generic.List[byte[]]"
foreach ($s in $sizes) {
  $res = [Drawing.Bitmap]::new($s, $s, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $rg = [Drawing.Graphics]::FromImage($res)
  $rg.CompositingMode = [Drawing.Drawing2D.CompositingMode]::SourceCopy
  $rg.CompositingQuality = [Drawing.Drawing2D.CompositingQuality]::HighQuality
  $rg.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $rg.PixelOffsetMode = [Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $rg.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::HighQuality
  $rg.DrawImage($bmp, 0, 0, $s, $s)
  $rg.Dispose()
  $ms = New-Object IO.MemoryStream
  $res.Save($ms, [Drawing.Imaging.ImageFormat]::Png)
  $images.Add($ms.ToArray())
  $ms.Dispose()
  $res.Dispose()
}
$bmp.Dispose()

$fs = [IO.File]::Create($outPath)
$bw = New-Object IO.BinaryWriter $fs
$bw.Write([UInt16]0)
$bw.Write([UInt16]1)
$bw.Write([UInt16]$sizes.Count)
$offset = 6 + 16 * $sizes.Count
for ($i = 0; $i -lt $sizes.Count; $i++) {
  $s = $sizes[$i]
  $data = $images[$i]
  $dim = if ($s -ge 256) { 0 } else { $s }
  $bw.Write([byte]$dim)
  $bw.Write([byte]$dim)
  $bw.Write([byte]0)
  $bw.Write([byte]0)
  $bw.Write([UInt16]1)
  $bw.Write([UInt16]32)
  $bw.Write([UInt32]$data.Length)
  $bw.Write([UInt32]$offset)
  $offset += $data.Length
}
foreach ($data in $images) { $bw.Write($data) }
$bw.Flush()
$bw.Close()
$fs.Close()
Write-Output ("icon written: " + $outPath + " (" + $sizes.Count + " sizes)")
