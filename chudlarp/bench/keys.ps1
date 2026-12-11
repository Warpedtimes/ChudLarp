# keys.ps1: press keys in the running larp window (brings it to the front first).
#   .\keys.ps1 Enter            .\keys.ps1 Space,Enter      .\keys.ps1 F -HoldMs 200
# Names: Enter Space Esc Tab Back Up Down Left Right F1..F12 A..Z 0..9, or a number (virtual-key code).
param([Parameter(Mandatory)] [string[]] $Keys, [int] $HoldMs = 80, [int] $GapMs = 400)
Add-Type -Namespace W -Name K -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(System.IntPtr h);
[DllImport("user32.dll")] public static extern bool ShowWindow(System.IntPtr h, int c);
[DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, System.UIntPtr extra);
[DllImport("user32.dll")] public static extern uint MapVirtualKey(uint code, uint type);
'@ -ErrorAction SilentlyContinue
$p = Get-Process larp -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
if (-not $p) { 'no larp window'; exit 1 }
[W.K]::ShowWindow($p.MainWindowHandle, 9) | Out-Null
[W.K]::SetForegroundWindow($p.MainWindowHandle) | Out-Null
Start-Sleep -Milliseconds 150
$named = @{ Enter = 0x0D; Space = 0x20; Esc = 0x1B; Tab = 0x09; Back = 0x08; Up = 0x26; Down = 0x28; Left = 0x25; Right = 0x27 }
foreach ($k in $Keys) {
    $vk = if ($named.ContainsKey($k)) { $named[$k] }
          elseif ($k -match '^F(\d+)$') { 0x6F + [int]$Matches[1] }
          elseif ($k -match '^[A-Z0-9]$') { [int][char]$k }
          else { [int]$k }
    $scan = [byte][W.K]::MapVirtualKey($vk, 0)
    [W.K]::keybd_event([byte]$vk, $scan, 0, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds $HoldMs
    [W.K]::keybd_event([byte]$vk, $scan, 2, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds $GapMs
}
"pressed: $($Keys -join ', ')"
