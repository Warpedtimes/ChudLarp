#!/bin/sh
# PGO build of larp (12-10). Step 1: instrumented ("gen"), step 2: optimised ("use").
# usage: pgo-build.sh gen|use
set -e
cd "${CHUDLARP_SRC:?set CHUDLARP_SRC to the repo folder}"
PGO="${CHUDLARP_PGO:?set CHUDLARP_PGO to a folder for profiles}"
case "$1" in
gen)
  RUSTFLAGS="-C target-cpu=native -Cprofile-generate=$PGO/raw" LARP_BUILD="LarpCity PGO-gen" \
    cargo build --profile fast -p larp --features larp-hle/pgo-gen --target-dir target-pgogen
  ;;
use)
  PD=$(ls ~/.rustup/toolchains/*/lib/rustlib/*/bin/llvm-profdata.exe | head -1)
  "$PD" merge -o $PGO/merged.profdata $PGO/raw/*.profraw
  RUSTFLAGS="-C target-cpu=native -Cprofile-use=$PGO/merged.profdata" LARP_BUILD="${LARP_BUILD:-LarpCity NEXT8 fat-LTO+PGO}" \
    cargo build --profile fast -p larp
  ;;
esac
