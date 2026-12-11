# User-config benchmark (2026-12-10): 3 minutes in the world (36 windows of 5 s), the user's real settings:
# FG 2x, DLSS 0.58 preset M, RT default (since 12-11), stream budget 2900, lowered sun shadows/particles/grass.
param(
    [Parameter(Mandatory)] [string] $Name,
    [string] $Bin = 'bin-next5',
    [string] $Cache = 'cache-next4',
    [hashtable] $Set = @{},
    [hashtable] $Settings = @{},
    [int] $MaxSeconds = 2400,
    [string] $Snapshot = 'data-snapshot-prologue',
    [string] $Script = 'play2.script',
    [int] $Shots = 60,
    [switch] $ShotsFromStart
)
$s = @{ directional_shadow_quality = 'low'; particle_quality = 'low'; grass_lod = '0.25'; lod_scale = '0.75' }
foreach ($k in $Settings.Keys) { $s[$k] = $Settings[$k] }
$e = @{ LARP_FRAME_GENERATION = '2x'; LARP_DLSS_PRESET = 'M' }
foreach ($k in $Set.Keys) { $e[$k] = $Set[$k] }
& (Join-Path $PSScriptRoot 'bench3.ps1') -Name $Name -Bin $Bin -Cache $Cache -Snapshot $Snapshot -Script $Script -ShotsFromStart:$ShotsFromStart `
    -Settings $s -Set $e -StreamBudget 2900 -WorldWindows 36 -MaxSeconds $MaxSeconds -Shots $Shots | Where-Object { $_ -match "UNSTICK|STALL|ran |avg_fps|in-world|still being made" }
& python -I (Join-Path $PSScriptRoot 'parse.py') (Join-Path $PSScriptRoot "logs\$Name.log.err") | Select-Object -Last 1
