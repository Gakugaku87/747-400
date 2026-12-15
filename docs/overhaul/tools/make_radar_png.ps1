# Recolour X-Plane's weather radar stripe (Resources/bitmaps/world/maps/RADAR.png,
# 256 x 2, both rows alike) to the ND's colours, for cockpit/EFIS/RADAR.png, which
# X-Plane 12.3 reads in its place (notes/ATA-34.md section 29). FCOM p.1151: red
# most intense, amber, green least; turbulence magenta.
#   X-Plane's yellow (x 77-127) -> the ND's amber
#   its magenta (x 216-254)     -> red
#   its last texel (x 255)      -> the ND's magenta (X-Plane's TEST pattern draws
#                                  its magenta band from it; turbulence read alike)
# (the ND's amber and magenta: the text images CRT Displays/TEXT TXT.2.28.amber
# and .magenta). Cyan, green and red stay.
# Usage: make_radar_png.ps1 -Src "<X-Plane>\Resources\bitmaps\world\maps\RADAR.png" -Out cockpit\EFIS\RADAR.png
param([string]$Src, [string]$Out)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$b = [System.Drawing.Bitmap]::FromFile($Src)
$n = New-Object System.Drawing.Bitmap $b.Width, $b.Height, ([System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
$changed = 0
for ($y = 0; $y -lt $b.Height; $y++) {
    for ($x = 0; $x -lt $b.Width; $x++) {
        $c = $b.GetPixel($x, $y)
        if ($c.R -eq 244 -and $c.G -eq 255 -and $c.B -eq 0) { $c = [System.Drawing.Color]::FromArgb(255, 179, 0); $changed++ }
        elseif ($c.R -eq 255 -and $c.G -eq 0 -and $c.B -eq 255 -and $x -lt $b.Width - 1) { $c = [System.Drawing.Color]::FromArgb(255, 0, 0); $changed++ }
        elseif ($c.R -eq 255 -and $c.G -eq 0 -and $c.B -eq 255) { $c = [System.Drawing.Color]::FromArgb(254, 0, 204); $changed++ }
        $n.SetPixel($x, $y, $c)
    }
}
$b.Dispose()
$n.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$n.Dispose()
"changed $changed pixels -> $Out"
$v = [System.Drawing.Bitmap]::FromFile($Out)
$prev = ''
for ($x = 0; $x -lt $v.Width; $x++) { $c = $v.GetPixel($x, 1); $s = "{0},{1},{2}" -f $c.R, $c.G, $c.B; if ($s -ne $prev) { "x $x : $s"; $prev = $s } }
"size $($v.Width) x $($v.Height) $($v.PixelFormat)"
$v.Dispose()
