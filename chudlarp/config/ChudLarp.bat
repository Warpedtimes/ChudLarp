@echo off
rem ChudLarp v2.3.0 launcher template (keyboard + mouse, frame generation 2x).
rem Put this .bat in the GTA VI folder (the one with game\game_scarlett_master.exe).
rem Edit LR below: the folder holding bin-chudlarp-2.3.0 (larp.exe + dlss + streamline + shader-replace),
rem the shader cache, data (saves/settings) and controls.ini (copy docs/controls.example.ini, or leave it out for the defaults).
rem Usage: "ChudLarp.bat"        -> frame generation 2x
rem        "ChudLarp.bat" nofg   -> frame generation off (lowest input lag)
rem Every switch below was benchmarked on a Ryzen 7 9800X3D + RTX 4060 8 GB + 32 GB, 1080p. See CHUDLARP.md.
setlocal
set "LR=%USERPROFILE%\Larp"
set "GAME=%~dp0game\game_scarlett_master.exe"

set "LARP_CACHE_DIR=%LR%\cache-chudlarp-2"
set "LARP_DATA_DIR=%LR%\data"
set "LARP_DLSS_PATH=%LR%\bin-chudlarp-2.3.0\dlss"
set "LARP_SHADER_REPLACE=%LR%\bin-chudlarp-2.3.0\shader-replace"
set "LARP_CONTROLS_INI=%LR%\controls.ini"

rem --- Controls: keyboard + mouse, PC key caps shown in the game's prompts ---
set "LARP_CONTROLS=mnk"
set "LARP_PROMPTS=keys"
set "LARP_MOUSE_CAMERA=direct"
set "LARP_KEYBOARD_DRIVING=1"
set "LARP_VEHICLE_AUTO_CENTER=0"
set "LARP_DISPLAY_MODE=borderless"
set "LARP_SKIP_INTRO=1"
rem Bink movies are NOT skipped (2026-12-08): LARP_SKIP_BINK=1 also skipped every in-game video that plays once, so TVs were solid green/black and the arcade game in the Feng Shui quest crashed. The first intro movie is still skipped by LARP_SKIP_INTRO.
set "LARP_SKIP_BINK=0"

rem --- Picture (benchmarked) ---
set "LARP_RESOLUTION=1920x1080"
set "LARP_UPSCALER=dlss"
rem 0.58 = DLSS balanced (1120x624 inside), same as the night of 2026-12-07 that the user found best. 0.67 + preset M with frame gen pushed the GPU to 100% (18-19 real fps outside the house).
set "LARP_UPSCALER_SCALE=0.58"
rem DLSS preset M (the default, sharper) again: user found K blurrier than last night's M (2026-12-08). K = ~1 fps lighter.
set "LARP_DLSS_PRESET=M"
set "LARP_REFLEX=on"
set "LARP_FRAME_GENERATOR=dlss"
rem Frame generation 2x by default (user asked 2026-12-09). Start with "nofg" to turn it off.
set "LARP_FRAME_GENERATION=2x"
if /i "%~1"=="fg" set "LARP_FRAME_GENERATION=2x"
if /i "%~1"=="nofg" set "LARP_FRAME_GENERATION=off"
rem 60 cap: the 40 cap was holding frames back (+7%%).
set "LARP_FRAME_RATE=60"
set "LARP_TEXTURE_DETAIL=2 levels down"
rem Texture stream budget 2900 MB (2026-12-09): auto was ~2400 and always full (pixelated textures); v1.3.0 notes suggest 2500-3500 on 8 GB cards. Lower it if fps drops hard or VRAM runs out with Discord open.

rem --- Performance (benchmarked) ---
rem CPU-visible VRAM through NVAPI + Resizable BAR: the unified-memory path for Windows 23H2 (+13%%, much steadier frames).
rem After updating to Windows 24H2 or later, D3D12 GPU upload heaps can replace this; retest then.
set "LARP_CVV=1"
rem Per-thread lookup caches: less lock contention on the CPU (+9%%).
set "LARP_TEXTURE_AT_CACHE=1"
set "LARP_COPY_MEMO=1"
rem 6 decompression workers instead of 12: the game already peaks near 19-20 GB of RAM on this PC.
set "LARP_DSTORAGE_WORKERS=6"
rem With SMT on, larp would start 12 pipeline workers; 8 keeps the loading memory spike down.
set "LARP_PRELOAD_THREADS=8"
rem Black / flashing textures fix (larpcity issue #433, Lynat1k patch): wait for the GPU to finish each frame before presenting.
set "LARP_PRESENT_WAIT=1"
rem NVIDIA shader fast paths from main (#484): native FMax/FMin, med3 clamps, legacy_mul shortcut. NVIDIA-only, own shader cache.
set "LARP_HOST_FLOAT=1"
rem Ray tracing (#2814): the scene structure rebuilt every frame is built fast instead of traced fast (static world structures unchanged).
set "LARP_RT_FAST_BUILD_TLAS=1"
rem Pixel shaders (#2960): one combined discard at the end instead of several exits.
set "LARP_DEFER_DISCARDS=1"
rem Shorter busy-wait in thread waits (FAQ starting value, max 200).
set "LARP_WAIT_SPIN_US=50"
rem Deferred list translation, auto (2026-12-10): prologue bench +1.6%% avg, p99 37.8 -> 35.9 ms; city bench neutral (GPU-bound there). larp picks larp-own or title threads by measured frame times.
set "LARP_DEFER_LISTS=auto"

rem --- NEXT6 (2026-12-10, city bench, same screenshots) ---
rem Plain IEEE multiplies in shaders (#5136): GPU 16.8 -> 14.0 ms/frame, +6%% fps. Only differs for 0 x infinity/NaN; no artifacts seen. Set to 0 if black pixels/flicker appear.
set "LARP_IEEE_MUL=1"
rem Parakeet copy coalescing: ~8,400 small heap copies per frame merged into ~160; CPU prep 4.9 -> 1.6 ms (helps CPU-heavy busy streets).
set "LARP_HEAP_COALESCE_GAP=4096"
set "LARP_COALESCE_FAST=1"
rem VRAM handling on 8 GB: kept textures are not thrown away every frame (#4834), best-fit texture packing (#5006), render targets placed so the NVIDIA driver does not triple them (#4573).
set "LARP_TRIM_CAP=1"
set "LARP_TRIM_V2=1"
set "LARP_TEXHEAP_FIT=1"
set "LARP_COMMITTED_RT_PLACED_TEST=1"
rem v1.1.0: submissions on a worker thread (#5706), steadier lows.
rem v2.0.0: new shader cache folder (cache-chudlarp-2): the first start recompiles shaders.
rem v2.3.0: same cache as v2.0.0. Present queue + async frame generation (FG off the render queue, steadier lows).
set "LARP_FG_PRESENT_QUEUE=1"
set "LARP_FG_ASYNC=1"
set "LARP_FG_ASYNC_DELAY_MS=11"
rem NVIDIA shader-cache trimmer (#5708): keeps the driver's mapped DXCache file from filling RAM; without it 32 GB PCs page and freeze for seconds (larpcity #3977).
set "LARP_DRIVER_CACHE_QUIET=1"
set "LARP_SUBMIT_AHEAD=1"
rem DLSS colour clamp (LARP_DLSS_SANITIZE) and title mask (LARP_DLSS_MASK) are on by default in this build.
if not exist "%LR%\logs" mkdir "%LR%\logs"
echo Starting GTA VI (ChudLarp v2.3.0, keyboard + mouse, frame generation %LARP_FRAME_GENERATION%)
echo In game: F10 settings, F9 performance panel, F7 first person, Alt+Enter fullscreen
pushd "%LR%"
"%LR%\bin-chudlarp-2.3.0\larp.exe" run "%GAME%" --console series-s --stream-budget 2900 --execute 2> "%LR%\logs\play-chudlarp.log"
set "RC=%ERRORLEVEL%"
popd
if not "%RC%"=="0" pause
exit /b %RC%
