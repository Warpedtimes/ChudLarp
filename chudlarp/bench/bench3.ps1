# Benchmark for the LarpCity v1.2.4 custom build (bin-124, cache-124), on a throwaway copy of the saves.
# Defaults match "Play Larp 1.2.4 (KBM).bat" with nofg (frame generation off). Override with -Set.
# Stops once N in-world report windows (5 s each, >1000 draws) are logged, or at -MaxSeconds.
# -Shots N: take a screenshot every N seconds once in the world (logs\<Name>-shotXX.png) to check for black flicker.
# Usage: .\bench3.ps1 -Name v124-base [-Set @{LARP_PRESENT_WAIT='0'}] [-WorldWindows 30] [-Shots 15]
param(
    [Parameter(Mandatory)] [string] $Name,
    [hashtable] $Set = @{},
    [int] $WorldWindows = 30,
    [int] $MaxSeconds = 600,
    [string] $Script = 'walk2.script',
    [string] $Bin = 'bin-124',
    [string] $Cache = 'cache-124',
    [int] $Shots = 0,
    [switch] $ShotsFromStart,
    [string] $Snapshot = 'data-snapshot',
    [hashtable] $Settings = @{},
    [ValidateSet('series-s','series-x')] [string] $Console = 'series-s',
    [int] $StreamBudget = 0
)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$lr = if ($env:CHUDLARP_ROOT) { $env:CHUDLARP_ROOT } else { Join-Path $env:USERPROFILE 'Larp' }  # folder with bin-*, cache-*, controls.ini
$larp = Join-Path $lr "$Bin\larp.exe"
$game = $env:CHUDLARP_GAME  # full path to game_scarlett_master.exe

$data = Join-Path $here 'data-run'
# a larp left by an aborted run holds files in data-run: end it first
Get-Process larp -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep -Seconds 2
if (Test-Path $data) { Remove-Item -Recurse -Force $data }
Copy-Item -Recurse (Join-Path $here $Snapshot) $data
if ($Settings.Count -gt 0) {
    $ini = Join-Path $data '7952987A\settings.ini'
    $txt = Get-Content $ini -Raw
    foreach ($k in $Settings.Keys) {
        if ($txt -notmatch "(?m)^$k = ") { throw "settings.ini has no $k" }
        $txt = $txt -replace "(?m)^$k = .*$", "$k = $($Settings[$k])"
    }
    [IO.File]::WriteAllText($ini, $txt)
}

$envs = [ordered]@{
    LARP_DATA_DIR             = $data
    LARP_CACHE_DIR            = Join-Path $lr $Cache
    LARP_DLSS_PATH            = Join-Path $lr "$Bin\dlss"
    LARP_SHADER_REPLACE       = Join-Path $lr "$Bin\shader-replace"
    LARP_CONTROLS_INI         = Join-Path $lr 'controls.ini'
    LARP_CONTROLS             = 'auto'
    LARP_PROMPTS              = 'keys'
    LARP_SKIP_INTRO           = '1'
    LARP_SKIP_BINK            = '1'
    LARP_DISPLAY_MODE         = 'borderless'
    LARP_RESOLUTION           = '1920x1080'
    LARP_UPSCALER             = 'dlss'
    LARP_UPSCALER_SCALE       = '0.58'
    LARP_REFLEX               = 'on'
    LARP_FRAME_GENERATOR      = 'dlss'
    LARP_FRAME_GENERATION     = 'off'
    LARP_FRAME_RATE           = '60'
    LARP_TEXTURE_DETAIL       = '2 levels down'
    LARP_CVV                  = '1'
    LARP_TEXTURE_AT_CACHE     = '1'
    LARP_COPY_MEMO            = '1'
    LARP_DSTORAGE_WORKERS     = '6'
    LARP_PRELOAD_THREADS      = '8'
    LARP_WAIT_SPIN_US         = '50'
    LARP_PRESENT_WAIT         = '1'
    LARP_NO_ADVISOR           = '1'
    LARP_HOST_FLOAT           = '1'
    LARP_RT_FAST_BUILD_TLAS   = '1'
    LARP_DEFER_DISCARDS       = '1'
}
$envs['LARP_INPUT_SCRIPT'] = Join-Path $here $Script
foreach ($k in $Set.Keys) { $envs[$k] = $Set[$k] }
# Clear LARP_* left in this PowerShell session by an earlier run (wb.ps1's preload set LARP_PRELOAD=1).
Get-ChildItem env: | Where-Object { $_.Name -like 'LARP_*' -and -not $envs.Contains($_.Name) } | ForEach-Object { Remove-Item "env:$($_.Name)" }
foreach ($k in $envs.Keys) { if ($envs[$k] -eq '') { Remove-Item "env:$k" -ErrorAction SilentlyContinue } else { Set-Item "env:$k" $envs[$k] } }

$log = Join-Path $here "logs\$Name.log"
$argList = @('run', "`"$game`"", '--console', $Console)
if ($StreamBudget -gt 0) { $argList += @('--stream-budget', "$StreamBudget") }
$argList += '--execute'
$p = Start-Process -FilePath $larp -ArgumentList $argList -WorkingDirectory $lr -RedirectStandardOutput $log -RedirectStandardError "$log.err" -PassThru
# A long shader compile makes the script's title presses (30-44 s) miss: wait for the
# pipelines, and if they took past 28 s, start again on the now warm cache.
$warm = [Diagnostics.Stopwatch]::StartNew()
$ready = $false
while (-not $p.HasExited -and $warm.Elapsed.TotalSeconds -lt $MaxSeconds) {
    Start-Sleep -Seconds 2
    try {
        $fs = [IO.File]::Open("$log.err", 'Open', 'Read', 'ReadWrite'); $sr = New-Object IO.StreamReader($fs)
        $t = $sr.ReadToEnd(); $sr.Close()
    } catch { $t = '' }
    if ($t -match 'every queued one is made') { $ready = $true; break }
}
if (-not $ready -and -not $p.HasExited) {
    "pipelines still being made after $([int]$warm.Elapsed.TotalSeconds) s: stopping (they are kept; run again)"
    Stop-Process -Id $p.Id -Force; Get-Process larp -ErrorAction SilentlyContinue | Stop-Process -Force; exit 0
}
if ($warm.Elapsed.TotalSeconds -gt 28 -and -not $p.HasExited) {
    "pipelines took $([int]$warm.Elapsed.TotalSeconds) s: restarting on the warm cache"
    Stop-Process -Id $p.Id -Force; Start-Sleep -Seconds 5
    Get-Process larp -ErrorAction SilentlyContinue | Stop-Process -Force
    Remove-Item -Recurse -Force $data; Copy-Item -Recurse (Join-Path $here $Snapshot) $data
    if ($Settings.Count -gt 0) {
        $ini = Join-Path $data '7952987A\settings.ini'; $txt = Get-Content $ini -Raw
        foreach ($k in $Settings.Keys) { $txt = $txt -replace "(?m)^$k = .*$", "$k = $($Settings[$k])" }
        [IO.File]::WriteAllText($ini, $txt)
    }
    $p = Start-Process -FilePath $larp -ArgumentList $argList -WorkingDirectory $lr -RedirectStandardOutput $log -RedirectStandardError "$log.err" -PassThru
}
$re = [regex]'fps, [\d.]+ ms/frame .*?\), (\d+) draws'
$sw = [Diagnostics.Stopwatch]::StartNew()
$world = 0; $shot = 0; $nextShot = 0; $idleSince = $null; $unstick = 0
$unstickKeys = @(@('Enter'), @('Space'), @('Enter','Enter'), @('F'), @('Esc','Enter'), @('Space','Space'))
$peakWS = 0.0; $minFreeGB = 999.0
while (-not $p.HasExited -and $sw.Elapsed.TotalSeconds -lt $MaxSeconds) {
    Start-Sleep -Seconds 5
    $world = 0
    try { $p.Refresh(); $peakWS = [math]::Max($peakWS, $p.WorkingSet64 / 1GB) } catch { }
    $minFreeGB = [math]::Min($minFreeGB, (Get-Counter '\Memory\Available MBytes').CounterSamples[0].CookedValue / 1KB)
    if ($minFreeGB -lt 0.1) { 'ABORT: available RAM below 0.1 GB'; break }
    try {
        $fs = [IO.File]::Open("$log.err", 'Open', 'Read', 'ReadWrite'); $sr = New-Object IO.StreamReader($fs)
        $text = $sr.ReadToEnd(); $sr.Close()
        $ms = $re.Matches($text)
        foreach ($m in $ms) { if ([int]$m.Groups[1].Value -gt 1000) { $world++ } }
        # Stall: never in the world, nothing left to compile, a near-empty frame for 150 s.
        $made = [regex]::Matches($text, '\((\d+) being made\)')
        $idle = $world -eq 0 -and $ms.Count -gt 0 -and [int]$ms[$ms.Count - 1].Groups[1].Value -lt 100 -and (($made.Count -gt 0 -and [int]$made[$made.Count - 1].Groups[1].Value -eq 0) -or ($text -match 'every queued one is made' -and $sw.Elapsed.TotalSeconds -gt 90))
        if ($idle) { if ($null -eq $idleSince) { $idleSince = $sw.Elapsed.TotalSeconds } } else { $idleSince = $null }
    } catch { }
    # Stuck before the world with nothing compiling: unstick it with key macros (a picker, a
    # prompt, a missed title press), a screenshot after each try; give up only when all fail.
    if ($null -ne $idleSince -and $sw.Elapsed.TotalSeconds - $idleSince -gt 20) {
        if ($unstick -lt $unstickKeys.Count) {
            $try = $unstickKeys[$unstick]; $unstick++
            $r = & (Join-Path $here 'keys.ps1') -Keys $try
            & (Join-Path $here 'shot.ps1') -Out (Join-Path $here ("logs\{0}-stuck{1}.png" -f $Name, $unstick)) | Out-Null
            "UNSTICK $unstick at $([int]$sw.Elapsed.TotalSeconds) s: $r"
            $idleSince = $sw.Elapsed.TotalSeconds
        } else { "STALL: stuck before the world after every unstick macro ($($unstickKeys.Count) tries)"; break }
    }
    if ($Shots -gt 0 -and ($world -gt 0 -or $ShotsFromStart) -and $sw.Elapsed.TotalSeconds -ge $nextShot) {
        $shot++; $nextShot = $sw.Elapsed.TotalSeconds + $Shots
        & (Join-Path $here 'shot.ps1') -Out (Join-Path $here ("logs\{0}-shot{1:D2}.png" -f $Name, $shot)) | Out-Null
    }
    if ($world -ge $WorldWindows) { break }
}
$secs = [int]$sw.Elapsed.TotalSeconds
# PGO runs (pgo-gen builds): ask larp to end itself so the profile is written.
if ($envs.Contains('LARP_PGO_STOP_FILE') -and -not $p.HasExited) {
    New-Item -ItemType File -Force $envs['LARP_PGO_STOP_FILE'] | Out-Null
    if (-not $p.WaitForExit(90000)) { "PGO stop file: larp did not end in 90 s" }
    Remove-Item -Force $envs['LARP_PGO_STOP_FILE'] -ErrorAction SilentlyContinue
}
if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force }
Get-Process larp -ErrorAction SilentlyContinue | Stop-Process -Force
for ($i = 0; $i -lt 20 -and (Get-Process larp -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 500 }
Start-Sleep -Seconds 1
$cfg = ($envs.GetEnumerator() | Where-Object Key -notmatch 'DIR|PATH|REPLACE|INI|SCRIPT' | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join ' '
"$cfg bin=$Bin console=$Console ran=${secs}s exited=$($p.HasExited)" | Set-Content (Join-Path $here "logs\$Name.cfg")
"ran ${secs}s, in-world windows: $world, larp peak RAM {0:N1} GB, lowest available RAM {1:N1} GB, screenshots: $shot" -f $peakWS, $minFreeGB
python -I (Join-Path $here 'parse.py') "$log.err"
