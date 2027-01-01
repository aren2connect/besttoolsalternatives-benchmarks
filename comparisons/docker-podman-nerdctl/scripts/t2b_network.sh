#!/bin/bash
# Test 2b, added after test 2: memory with 30 containers in one shared network, as Compose makes it. usage: MODE=... ROUND=... t2b_network.sh
. "$(dirname "$0")/lib.sh"; clean; $E network rm shared >/dev/null 2>&1; $E network create shared >/dev/null
for i in $(seq 30); do $E run -d --name s$i --network shared $ALPINE sleep 10000 >/dev/null; done; sleep 5
[ $M = rootless ] && x=$(sudo python3 "$HERE/mem.py") || x=$(python3 "$HERE/mem.py")
out 2b-memory-network.jsonl --argjson n $($E ps -q | wc -l) --argjson x "$x" '{containers:30,shared_network:true,running:$n}+$x'; clean; $E network rm shared >/dev/null
