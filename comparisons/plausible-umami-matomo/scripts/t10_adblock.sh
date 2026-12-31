# Test 10: Firefox with uBlock Origin in its default settings, 3 runs per tool, with a control run without the blocker each time.
. ~/b/lib.sh; V=(plausible umami matomo)
for r in 1 2 3; do for k in 0 1 2; do t=${V[$(((k+r-1)%3))]}; only $t; for m in off on; do a=$(settled $t); x=$(docker run --rm --network host --ipc host -v ~/b/t:/t ff python3 /t/ff.py $t $m 2>&1 | tail -1); n=$(settled $t)
 echo "{\"tool\":\"$t\",\"run\":$r,\"blocker\":\"$m\",\"counted\":$((n-a)),\"browser\":$x}" | tee -a $R/10-adblock.jsonl; done; done; done
