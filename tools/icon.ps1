# Makes the program's icon, art\icon.ico, and the tray icon, art\tray.png, from the first standing picture.
Add-Type -AssemblyName System.Drawing
$art = Join-Path (Split-Path $PSScriptRoot) 'art'
$dragon = [Drawing.Bitmap]::new("$art\frames\idle\000.png")
$images = foreach ($size in 16, 32, 48, 64, 128, 256) {
    $badge = [Drawing.Bitmap]::new($size, $size)
    $g = [Drawing.Graphics]::FromImage($badge)
    $g.SmoothingMode = 'AntiAlias'
    $g.InterpolationMode = 'HighQualityBicubic'
    $g.PixelOffsetMode = 'HighQuality'
    $line = [math]::Max(1, $size * 0.04)
    $circle = [Drawing.RectangleF]::new($line / 2, $line / 2, $size - $line, $size - $line)
    $g.FillEllipse([Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(244, 236, 214)), $circle)
    $round = [Drawing.Drawing2D.GraphicsPath]::new()
    $round.AddEllipse($circle)
    $g.SetClip($round)
    # The head and neck: 164 pixels square from (34, 112).
    $g.DrawImage($dragon, [Drawing.RectangleF]::new(0, 0, $size, $size), [Drawing.RectangleF]::new(34, 112, 164, 164), 'Pixel')
    $g.ResetClip()
    $g.DrawEllipse([Drawing.Pen]::new([Drawing.Color]::FromArgb(38, 32, 30), $line), $circle)
    $g.Dispose()
    $stream = [IO.MemoryStream]::new()
    $badge.Save($stream, 'Png')
    if ($size -eq 32) { [IO.File]::WriteAllBytes("$art\tray.png", $stream.ToArray()) }
    $badge.Dispose()
    [pscustomobject]@{ Size = $size; Bytes = $stream.ToArray() }
}
$dragon.Dispose()
$file = [IO.BinaryWriter]::new([IO.File]::Create("$art\icon.ico"))
foreach ($n in 0, 1, $images.Count) { $file.Write([uint16]$n) }
$offset = 6 + 16 * $images.Count
foreach ($image in $images) {
    foreach ($n in ($image.Size % 256), ($image.Size % 256), 0, 0) { $file.Write([byte]$n) }
    $file.Write([uint16]1); $file.Write([uint16]32)
    $file.Write([uint32]$image.Bytes.Length); $file.Write([uint32]$offset)
    $offset += $image.Bytes.Length
}
foreach ($image in $images) { $file.Write($image.Bytes) }
$file.Close()
