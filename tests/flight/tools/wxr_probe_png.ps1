# Turn the weather probe's grid (FlyWithLua B747_wxr_probe.lua,
# Output/B747_flighttest/wxr_probe.csv) into one PNG an altitude, north up with
# the airplane at the centre, and print how finely the precipitation varies.
# Colours are relative to the grid's largest value: green below a third,
# yellow below two thirds, red above; grey is no precipitation.
param(
    [string]$Csv = "",
    [string]$OutDir = "",
    [int]$Px = 8
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$xp = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..\..\..')).Path
if ($Csv -eq '') { $Csv = Join-Path $xp 'Output\B747_flighttest\wxr_probe.csv' }
if ($OutDir -eq '') { $OutDir = Split-Path $Csv }
$rows = Import-Csv $Csv
if ($rows.Count -eq 0) { throw "no rows in $Csv" }
$n = ([int]($rows | Measure-Object -Property i -Maximum).Maximum) + 1
$max = [double]($rows | ForEach-Object { [double]$_.precip_rate_alt } | Measure-Object -Maximum).Maximum
$us = $rows | ForEach-Object { [double]$_.us } | Measure-Object -Average -Maximum
"points {0}, grid {1} x {1}, precip_rate_alt max {2}, call mean {3:N1} us max {4:N1} us" -f $rows.Count, $n, $max, $us.Average, $us.Maximum
foreach ($g in ($rows | Group-Object alt_m)) {
    $vals = $g.Group | ForEach-Object { [double]$_.precip_rate_alt }
    $m = $vals | Measure-Object -Minimum -Maximum -Average
    $distinct = ($vals | ForEach-Object { [math]::Round($_, 4) } | Sort-Object -Unique).Count
    $wet = ($vals | Where-Object { $_ -gt 0 }).Count
    $turb = $g.Group | ForEach-Object { [double]$_.turbulence_alt } | Measure-Object -Minimum -Maximum
    $cov = ($g.Group | ForEach-Object { "{0}/{1:N2}/{2}-{3}" -f $_.c1_type, [double]$_.c1_cov, $_.c1_base, $_.c1_top } | Sort-Object -Unique)
    "alt {0} m: precip min {1} max {2} mean {3:N4}, {4} distinct, {5} of {6} wet; turbulence {7}..{8}; layer 1 (type/cov/base-top): {9} kinds, e.g. {10}" -f `
        $g.Name, $m.Minimum, $m.Maximum, $m.Average, $distinct, $wet, $vals.Count, $turb.Minimum, $turb.Maximum, $cov.Count, ($cov | Select-Object -First 3) -join ' '
    $bmp = New-Object System.Drawing.Bitmap ($n * $Px), ($n * $Px)
    $gr = [System.Drawing.Graphics]::FromImage($bmp)
    foreach ($r in $g.Group) {
        $v = [double]$r.precip_rate_alt
        if ($v -le 0 -or $max -le 0) { $c = [System.Drawing.Color]::FromArgb(40, 40, 40) }
        elseif ($v -lt $max / 3) { $c = [System.Drawing.Color]::FromArgb(0, 200, 0) }
        elseif ($v -lt 2 * $max / 3) { $c = [System.Drawing.Color]::FromArgb(230, 200, 0) }
        else { $c = [System.Drawing.Color]::FromArgb(230, 0, 0) }
        $b = New-Object System.Drawing.SolidBrush $c
        $gr.FillRectangle($b, [int]$r.i * $Px, ($n - 1 - [int]$r.j) * $Px, $Px, $Px)
        $b.Dispose()
    }
    $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::White), 1
    $cx = [int](($n * $Px) / 2)
    $gr.DrawLine($pen, $cx - 6, $cx, $cx + 6, $cx)
    $gr.DrawLine($pen, $cx, $cx - 6, $cx, $cx + 6)
    $gr.Dispose()
    $out = Join-Path $OutDir ("wxr_probe_{0}m.png" -f $g.Name)
    $bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    "  saved $out"
}
