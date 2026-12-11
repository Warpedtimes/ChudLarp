#!/bin/bash
# Progress stream for exp.sh: new exp.log lines plus the live run's state every 90 s. Exits on "END <name>".
P="$(cd "$(dirname "$0")" && pwd)"; END="END $1"; seen=$(wc -l < "$P/exp.log" 2>/dev/null || echo 0); last=""
while true; do
  n=$(wc -l < "$P/exp.log" 2>/dev/null || echo 0)
  if [ "$n" -gt "$seen" ]; then tail -n +$((seen+1)) "$P/exp.log"; seen=$n; fi
  grep -q "$END" "$P/exp.log" 2>/dev/null && exit 0
  f=$(ls -t "$P"/logs/$1-*.log.err 2>/dev/null | head -1)
  if [ -n "$f" ]; then
    s="$(basename "$f" .log.err): $(grep -oE '\([0-9]+ being made\)|[0-9]+ draws/frame' "$f" | tail -1) in-world $(grep -cE '[0-9]{4} draws/frame' "$f")/36"
    [ "$s" != "$last" ] && echo "$(date +%H:%M) $s"; last="$s"
  fi
  sleep 90
done
