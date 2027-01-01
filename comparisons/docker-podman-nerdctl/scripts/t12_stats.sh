#!/bin/bash
# Test 12: figures in "stats" against what Linux itself counts. load: 50 MB in memory and half a core. idle: busy for 5 s, then nothing.
. "$(dirname "$0")/lib.sh"; clean
$E run -d --name load --memory 128m --cpus 0.5 $ALPINE sh -c 'dd if=/dev/zero of=/dev/shm/x bs=1M count=50 2>/dev/null; while :; do :; done' >/dev/null
$E run -d --name idle $ALPINE sh -c 'timeout 5 sh -c "while :; do :; done"; sleep 1000' >/dev/null; sleep 9
cg() { echo /sys/fs/cgroup$(sudo cut -d: -f3 /proc/$($E inspect -f '{{.State.Pid}}' $1)/cgroup); }
use() { awk '/usage_usec/{print $2}' $1/cpu.stat; }
for c in load idle; do d=$(cg $c); [ -f $d/cpu.stat ] || d=$(dirname $d); a=$(use $d); t=$(now); sleep 3; b=$(use $d); el=$(since $t)
 l=$(echo "scale=1;($b-$a)/10000/$el" | bc | sed 's/^\./0./'); m=$(($(cat $d/memory.current)/1048576))
 one=$($E stats --no-stream --format '{{.Name}}|{{.CPUPerc}}|{{.MemUsage}}' | grep "$c|")
 live=$(timeout 7 script -qec "stty cols 200 rows 50; $E stats --format '{{.Name}}|{{.CPUPerc}}|{{.MemUsage}}'" /dev/null </dev/null 2>/dev/null | sed 's/\x1b\[[0-9;?]*[a-zA-Z]//g' | tr -d '\r' | grep -o "$c|[^/]*" | tail -1)
 out 12-stats.jsonl --arg c $c --argjson l "$l" --argjson m $m --arg o "$one" --arg v "$live" '{container:$c,linux_cpu_percent:$l,linux_memory_mb:$m,stats_once:$o,stats_live_last:$v}'; done; clean
