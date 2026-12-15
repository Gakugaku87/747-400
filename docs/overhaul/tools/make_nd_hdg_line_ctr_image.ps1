# Make the custom acf's selected heading line for the centred compass rose
# (2026-12-16, DSP-22's remainder; FCOM p.1142 (10.40.34): a dashed line
# from the selected heading marker to the airplane symbol; p.1009's figure,
# MAP CTR), in cockpit_3d/generic/EFIS/Maps/Centered:
#  - heading_bug_line_ctr: 4 x 232, turned about a point 116 pixels below
#    its middle (panel_nd_ctr_hdg_bug.lua: the centred rose's pivot), so row
#    r is 232 - r pixels out and row 0 is at the bug's end. The stock
#    expanded line's dashes (heading_bug_line-1: 2 pixels wide in columns
#    1-2, magenta 255 76 255, 10 rows on and 32 off from row 1), from row 1
#    (231 out: the bug's middle bar, 231-241) to row 220 (12 out: past the
#    MAP CTR airplane symbol's apex, 6.5 above the rose's centre).
# Nothing needs installing: Windows PowerShell 5.1 and System.Drawing.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File make_nd_hdg_line_ctr_image.ps1
#
# The image is written as heading_bug_line_ctr-1.png, the one shown, and a
# transparent heading_bug_line_ctr.png of the same size, as the stock
# instruments have.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..\..')
$dir = Join-Path $root 'cockpit_3d\generic\EFIS\Maps\Centered'

$MAGENTA = [System.Drawing.Color]::FromArgb(255, 255, 76, 255)   # the stock line's
$W, $H = 4, 232
$ON, $PERIOD = 10, 42       # the stock dashes: 10 on, 32 off
$FIRST, $LAST = 1, 220      # 231 to 12 pixels from the pivot

$b = New-Object System.Drawing.Bitmap $W, $H
for ($y = 0; $y -lt $H; $y++) { for ($x = 0; $x -lt $W; $x++) { $b.SetPixel($x, $y, [System.Drawing.Color]::Transparent) } }
$rows = @()
for ($s = $FIRST; $s + $ON - 1 -le $LAST; $s += $PERIOD) {
    for ($y = $s; $y -lt $s + $ON; $y++) { $b.SetPixel(1, $y, $MAGENTA); $b.SetPixel(2, $y, $MAGENTA) }
    $rows += ("{0}-{1}" -f $s, ($s + $ON - 1))
}
$b.Save((Join-Path $dir 'heading_bug_line_ctr-1.png'), [System.Drawing.Imaging.ImageFormat]::Png)
$clear = New-Object System.Drawing.Bitmap $W, $H
$clear.Save((Join-Path $dir 'heading_bug_line_ctr.png'), [System.Drawing.Imaging.ImageFormat]::Png)
$clear.Dispose(); $b.Dispose()
Write-Host ("heading_bug_line_ctr ({0} x {1}): dashes on rows {2}" -f $W, $H, ($rows -join ' '))
