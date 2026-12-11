# Contact sheet of a run's screenshots: logs\<Name>-shotXX.png tiled 4 across, numbered.
param([Parameter(Mandatory)] [string] $Name, [int] $From = 1, [int] $Count = 16, [int] $W = 480)
Add-Type -AssemblyName System.Drawing
$files = Get-ChildItem (Join-Path $PSScriptRoot 'logs') -Filter "$Name-shot*.png" | Sort-Object Name | Select-Object -Skip ($From - 1) -First $Count
$h = [int]($W * 9 / 16); $cols = 4; $rows = [math]::Ceiling($files.Count / $cols)
$sheet = New-Object Drawing.Bitmap ($W * $cols), ($h * $rows)
$g = [Drawing.Graphics]::FromImage($sheet)
$font = New-Object Drawing.Font 'Arial', 16, ([Drawing.FontStyle]::Bold)
$i = 0
foreach ($f in $files) {
    $img = [Drawing.Image]::FromFile($f.FullName)
    $x = ($i % $cols) * $W; $y = [math]::Floor($i / $cols) * $h
    $g.DrawImage($img, $x, $y, $W, $h); $img.Dispose()
    $label = ($f.BaseName -replace '.*shot', '')
    $g.FillRectangle([Drawing.Brushes]::Black, $x, $y, 44, 26); $g.DrawString($label, $font, [Drawing.Brushes]::Yellow, $x + 2, $y + 2)
    $i++
}
$out = Join-Path $PSScriptRoot "logs\$Name-sheet$From.jpg"
$sheet.Save($out, [Drawing.Imaging.ImageFormat]::Jpeg); $g.Dispose(); $sheet.Dispose()
$out
