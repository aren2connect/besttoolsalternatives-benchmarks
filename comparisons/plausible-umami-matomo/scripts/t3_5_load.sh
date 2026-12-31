# Tests 3 and 5: memory after start, then 10/50/100/500 views per second for 30 s each, 5 runs. Only stored views count.
. ~/b/lib.sh; V=(plausible umami matomo)
for r in $(seq ${1:-5}); do for k in 0 1 2; do t=${V[$(((k+r-1)%3))]}; stop_all; restore $t base; s=$(up $t); sleep 60
 echo "{\"tool\":\"$t\",\"run\":$r,\"start_s\":$s,\"idle_mb\":$(mem $t),\"disk_mb\":$(disk $t)}" | tee -a $R/3-memory.jsonl
 python3 ~/b/load.py $t 10 15 $((r*10)) >/dev/null; b=$(settled $t)
 for q in 10 50 100 500; do
  python3 ~/b/load.py $t $q 30 $((r*10+${#q}+q/50)) > /tmp/l.json & w=$!; m=0; while kill -0 $w 2>/dev/null; do x=$(mem $t); [ $x -gt $m ] && m=$x; sleep 2; done
  n=$(settled $t); echo "{\"run\":$r,\"stored\":$((n-b)),\"peak_mb\":$m,\"load\":$(cat /tmp/l.json)}" | tee -a $R/5-load.jsonl; b=$n; done; done; done
