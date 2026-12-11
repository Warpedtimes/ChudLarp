# wb.ps1: warm a cache, then benchmark. Runs ub.ps1 until a run reaches the world
# (each run that is still compiling pipelines keeps what it compiled), then does -Runs
# measured runs and prints one summary line per run plus their average.
# A run that stalls before the world (bench3.ps1's STALL check) stops everything.
#   .\wb.ps1 -Name n19 -Bin bin-chudlarp-2.0.0 -Cache cache-chudlarp-2 -Set (std) -Runs 2
#   std: the ChudLarp standard switch set; pass -Extra @{LARP_X='1'} to add to it.
param(
    [Parameter(Mandatory)] [string] $Name,
    [Parameter(Mandatory)] [string] $Bin,
    [string] $Cache = 'cache-chudlarp-2',
    [string] $Snapshot = 'data-snapshot-day',
    [hashtable] $Set = $null,
    [hashtable] $Extra = @{},
    [switch] $NoStd,
    [int] $Runs = 1,
    [int] $MaxWarm = 5,
    [int] $MaxSeconds = 570,
    [string] $Script = 'play2.script',
    [switch] $ShotsFromStart,
    [switch] $NoPreload
)
$std = @{ LARP_TRIM_CAP = '1'; LARP_TEXHEAP_FIT = '1'; LARP_HEAP_COALESCE_GAP = '4096'; LARP_COALESCE_FAST = '1';
    LARP_COMMITTED_RT_PLACED_TEST = '1'; LARP_IEEE_MUL = '1'; LARP_TRIM_V2 = '1'; LARP_SUBMIT_AHEAD = '1' }
if ($null -eq $Set) { $Set = if ($NoStd) { @{} } else { $std } }
$e = @{}; foreach ($k in $Set.Keys) { $e[$k] = $Set[$k] }; foreach ($k in $Extra.Keys) { $e[$k] = $Extra[$k] }
$ub = Join-Path $PSScriptRoot 'ub.ps1'
# Fast warm-up first: a preload run (compiles every listed pipeline with all threads at normal priority,
# then exits), so the measured runs don't spend their time compiling at the menu's below-normal priority.
if (-not $NoPreload) {
    $pre = @{}; foreach ($k in $e.Keys) { $pre[$k] = $e[$k] }
    $pre['LARP_PRELOAD'] = '1'; $pre['LARP_PRELOAD_THREADS'] = 'max'; $pre['LARP_PIPELINE_HOLD_PRIORITY'] = 'normal'
    $t0 = Get-Date
    & $ub -Name "$Name-pre" -Bin $Bin -Cache $Cache -Snapshot $Snapshot -Set $pre -MaxSeconds 6000 -Script $Script | Out-Null
    "[$Name-pre] preload done in $([int]((Get-Date) - $t0).TotalMinutes) min"
}
$results = @()
$warm = 0; $run = 0; $stalls = 0
while ($run -lt $Runs) {
    $tag = if ($run -eq 0 -and $results.Count -eq 0) { "$Name-w$warm" } else { "$Name-r$run" }
    $out = (& $ub -Name $tag -Bin $Bin -Cache $Cache -Snapshot $Snapshot -Set $e -MaxSeconds $MaxSeconds -Script $Script -ShotsFromStart:$ShotsFromStart) -join "`n"
    if ($out -match 'STALL') {
        # A cold run can stall once (the script's inputs went by while compiling); twice in a row is a real hang.
        $stalls++
        if ($stalls -ge 2) { "[$tag] STALL before the world twice in a row: real hang, stopping"; break }
        "[$tag] STALL before the world (once): retrying with what it compiled"; $warm++; continue
    }
    $stalls = 0
    $m = [regex]::Match($out, 'avg_fps=([\d.]+)\s+median_fps=([\d.]+)\s+low_fps=([\d.]+)\s+cpu_prep_ms=([\d.]+)\s+gpu_ms=([\d.]+).*?p99_frametime_ms=([\d.]+)')
    if ($m.Success) {
        $r = [pscustomobject]@{ run = $tag; avg = [double]$m.Groups[1].Value; median = [double]$m.Groups[2].Value;
            low = [double]$m.Groups[3].Value; cpu = [double]$m.Groups[4].Value; gpu = [double]$m.Groups[5].Value; p99 = [double]$m.Groups[6].Value }
        $results += $r; $run++
        "[$tag] avg $($r.avg)  median $($r.median)  low $($r.low)  cpu $($r.cpu)  gpu $($r.gpu)  p99 $($r.p99)"
    } else {
        $warm++
        "[$tag] not in the world yet (warming): $(($out -split "`n")[-1])"
        if ($warm -ge $MaxWarm) { "gave up after $MaxWarm warm-up runs"; break }
    }
}
if ($results.Count -gt 0) {
    $a = ($results | Measure-Object avg -Average).Average
    $l = ($results | Measure-Object low -Average).Average
    $g = ($results | Measure-Object gpu -Average).Average
    "SUMMARY $Name ($($results.Count) runs): avg {0:N1}  low {1:N1}  gpu {2:N1} ms" -f $a, $l, $g
}
