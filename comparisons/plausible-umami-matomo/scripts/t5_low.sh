# Repeat of the 10 views per second step. The first version reused idle connections that the servers had just closed; that was our load script, not the tools.
. ~/b/lib.sh; V=(plausible umami matomo)
for r in 1 2 3 4 5; do for k in 0 1 2; do t=${V[$(((k+r-1)%3))]}; fresh $t; python3 ~/b/load.py $t 10 15 $((r*10)) >/dev/null; b=$(settled $t)
 python3 ~/b/load.py $t 10 30 $((r*10+2)) > /tmp/l.json & w=$!; m=0; while kill -0 $w 2>/dev/null; do x=$(mem $t); [ $x -gt $m ] && m=$x; sleep 2; done
 n=$(settled $t); echo "{\"run\":$r,\"stored\":$((n-b)),\"peak_mb\":$m,\"load\":$(cat /tmp/l.json)}" | tee -a $R/5-load-10-repeat.jsonl; done; done
