# Test 1: does it count correctly? 5 runs, each from a freshly restored installation. Order rotates per run.
. ~/b/lib.sh; O=$R/1-count.jsonl; V=(plausible umami matomo matomo-nocookie); N=${2:-200}
for r in $(seq ${1:-5}); do for k in 0 1 2 3; do v=${V[$(((k+r-1)%4))]}; [ -n "$ONLY" ] && [ "$ONLY" != $v ] && continue; t=${v%-nocookie}
 fresh $t; s=$(pwrun /t/visit.py $v 8$r.20 $N); n=$(settled $t); c=$(bash ~/b/count.sh $t)
 echo "{\"tool\":\"$v\",\"run\":$r,\"batch\":\"${BATCH:-1}\",\"sent\":$s,\"stored\":$c}" | tee -a $O; done; done
