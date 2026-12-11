# Screenshot of the larp window (or the primary screen) to a PNG, downscaled for quick viewing.
param([string] $Out = "$PSScriptRoot\logs\shot.png")
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class W { [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; } }
'@
$p = Get-Process larp -ErrorAction SilentlyContinue | Where-Object MainWindowHandle -ne 0 | Select-Object -First 1
if ($p) { $r = New-Object W+RECT; [void][W]::GetWindowRect($p.MainWindowHandle, [ref]$r); $rect = [Drawing.Rectangle]::FromLTRB($r.L, $r.T, $r.R, $r.B) }
else { $rect = [Windows.Forms.Screen]::PrimaryScreen.Bounds }
$bmp = New-Object Drawing.Bitmap $rect.Width, $rect.Height
$g = [Drawing.Graphics]::FromImage($bmp); $g.CopyFromScreen($rect.Location, [Drawing.Point]::Empty, $rect.Size)
$small = New-Object Drawing.Bitmap $bmp, ([int]($rect.Width / 2)), ([int]($rect.Height / 2))
$small.Save($Out, [Drawing.Imaging.ImageFormat]::Png); $g.Dispose(); $bmp.Dispose(); $small.Dispose()
"saved $Out ($($rect.Width)x$($rect.Height))"
