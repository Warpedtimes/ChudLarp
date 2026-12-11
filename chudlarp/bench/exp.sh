#!/bin/bash
# exp.sh NAME RUNS "PS-hashtable extras" [BIN]
#   e.g. exp.sh pw0 2 "@{LARP_PRESENT_WAIT='0'}"
# Runs wb.ps1 on the day save with the current v2 build, appends progress and results to exp.log.
NAME=$1; RUNS=${2:-2}; EXTRA=${3:-@{\}}; BIN=${4:-bin-chudlarp-2.0.0}
HERE="$(cd "$(dirname "$0")" && pwd)"; LOG="$HERE/exp.log"
say() { echo "$(date +%H:%M) $*" >> "$LOG"; }
cd "$HERE"
say "START $NAME ($RUNS runs) extra=$EXTRA bin=$BIN"
powershell -NoProfile -ExecutionPolicy Bypass -Command "& .\wb.ps1 -Name $NAME -Bin $BIN -Cache ${CHUDLARP_CACHE:-cache-chudlarp-2} -Runs $RUNS -NoPreload -Extra $EXTRA" 2>&1 | while read -r l; do [ -n "$l" ] && say "$l"; done
say "END $NAME"
