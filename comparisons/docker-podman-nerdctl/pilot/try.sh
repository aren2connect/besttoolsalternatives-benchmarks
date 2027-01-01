#!/bin/bash
# Functional pilot: does it work, not how fast. Removes nothing; the test VM is reset afterwards.
# usage: try.sh <name> <port> "<engine command>" "<compose command>"
N=$1; P=$2; E=$3; C=$4
W=~/p/$N
[ -e "$W" ] && { echo "$W exists already, pick another name"; exit 1; }
cp -r ~/p/project "$W" && cd "$W" || exit 1
printf 'WEB_PORT=%s\nDB_PASSWORD=test-only\n' "$P" > .env

s() {
  local title=$1; shift
  printf '\n### %s\n$ %s\n' "$title" "$*"
  timeout 45 bash -c "$*" 2>&1 | tail -n "${L:-12}"
  echo "rc=${PIPESTATUS[0]}"
}
cid() { $E ps -a --format '{{.Names}}' | grep -E "^$N[-_]$1[-_]" | head -1; }

s "versions" "$E version | head -30; $C version"
L=25 s "compose up" "$C up -d"
for _ in $(seq 20); do curl -fs "localhost:$P" >/dev/null && break; sleep 1; done
s "web answers" "curl -fsS localhost:$P"
s "compose ps" "$C ps"
K=$(cid count); B=$(cid biglog); O=$(cid load); DB=$(cid db); WB=$(cid web)
echo "names: $K $B $O $DB $WB"

s "log lines, one container (expect 1000)" "$E logs $K 2>&1 | grep -c line-"
s "log tail" "$E logs --tail 2 $K"
s "log since, with timestamps" "$E logs --since 10m -t $K 2>&1 | tail -1"
s "log follow, 2 seconds" "timeout 2 $E logs -f --tail 1 $K; true"
s "logs, whole project (expect 1000 line- lines)" "$C logs 2>&1 | grep -c line-"
s "logs, one service with tail" "$C logs --tail 2 count"
s "big log, lines still available (wrote 100000, limit 2x1MB)" "$E logs $B 2>&1 | grep -c 0123"
s "log driver" "$E inspect -f '{{json .HostConfig.LogConfig}}' $B"

s "stats, all containers" "$E stats --no-stream"
s "stats, one container" "$E stats --no-stream $O"
s "stats, json" "$E stats --no-stream --format '{{json .}}' $O"
s "compose stats" "$C stats --no-stream"
PID=$($E inspect -f '{{.State.Pid}}' "$O")
CG=/sys/fs/cgroup$(sudo cut -d: -f3 "/proc/$PID/cgroup")
use() { awk '/^usage_usec/{print $2}' "$CG/cpu.stat"; }
printf '\n### load container according to Linux (%s)\n' "$CG"
echo "memory=$(cat "$CG/memory.current") limit=$(cat "$CG/memory.max") cpu.max=$(cat "$CG/cpu.max")"
a=$(use); sleep 2; b=$(use); echo "cpu_percent=$(( (b - a) / 20000 ))"

s "health status" "$E inspect $DB | grep -A2 -m1 -E '\"Health(check)?\": *\{'"
s "exec" "$E exec $DB psql -U postgres -tc 'select 42'"
s "copy a file out" "$E cp $WB:/etc/nginx/nginx.conf ./x.conf && wc -l x.conf"
s "top" "$E top $WB"
s "restart one service" "$C restart count"
sleep 2
s "log lines after restart (expect 2000)" "$E logs $K 2>&1 | grep -c line-"
sed -i 's/nginx:1.29-alpine/nginx:1.29.0-alpine/' compose.yml
L=20 s "change image, up again" "$C up -d"
sleep 2
s "image now used" "$E inspect -f '{{.Config.Image}}' $(cid web); curl -fsS localhost:$P"
s "disk use" "$E system df"
s "stop" "$C stop"
s "start" "$C start"
sleep 2
s "web answers after start" "curl -fsS localhost:$P"
s "stop again" "$C stop"
