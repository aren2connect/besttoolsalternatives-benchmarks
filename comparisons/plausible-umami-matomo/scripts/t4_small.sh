# Test 4: the same installation on a server booted with less memory and no swap. 60 s at 10 views per second, then the dashboard.
# The browser for the dashboard needs memory on the same server, so that part is counted separately and comes last.
. ~/b/lib.sh; V=(plausible umami matomo); sudo swapoff -a; docker stop -t 1 site >/dev/null; T=$(awk '/MemTotal/{print int($2/1024)}' /proc/meminfo); oom(){ awk '/^oom_kill /{print $2}' /proc/vmstat; }
rc(){ docker inspect -f '{{.RestartCount}}' $(dc $1 ps -aq) | awk '{s+=$1}END{print s+0}'; }
for r in 1 2 3; do for k in 0 1 2; do t=${V[$(((k+r-1)%3))]}; stop_all; restore $t base; k0=$(oom); s=$(timeout 300 bash -c ". ~/b/lib.sh; up $t" || echo failed); sleep 20
 b=$(timeout 120 bash -c ". ~/b/lib.sh; settled $t" 2>/dev/null | tail -1); python3 ~/b/load.py $t 10 60 $((r+70)) > /tmp/l.json; m=$(mem $t); f=$(free -m | awk '/Mem/{print $7}'); n=$(timeout 120 bash -c ". ~/b/lib.sh; settled $t" 2>/dev/null | tail -1); k1=$(oom); c1=$(rc $t)
 d=$(timeout 150 docker run --rm --network host --ipc host -v ~/b/t:/t pw python /t/dash.py $t today 1 2>&1 | tail -1 | cut -c1-600); case "$d" in "{"*) ;; *) d=$(python3 -c 'import json,sys;print(json.dumps("failed: "+sys.argv[1]))' "$d");; esac
 echo "{\"server_mb\":$T,\"tool\":\"$t\",\"run\":$r,\"start\":\"$s\",\"oom_kills\":$((k1-k0)),\"restarts\":$c1,\"before\":\"$b\",\"after\":\"$n\",\"used_mb\":${m:-0},\"free_mb\":$f,\"load\":$(cat /tmp/l.json),\"oom_kills_with_browser\":$(($(oom)-k1)),\"dash\":$d}" | tee -a $R/4-small.jsonl; done; done
