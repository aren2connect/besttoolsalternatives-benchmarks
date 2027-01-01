#!/bin/bash
# Walks through the hands-on steps. usage: walk.sh <name> <port> "<engine>" "<compose>"
# "down -v" and "prune" only touch what this script made on a clean test VM.
N=$1; P=$2; E=$3; C=$4; W=~/p/$N
cp -r ~/p/project "$W" && cd "$W" || exit 1
printf 'WEB_PORT=%s\nDB_PASSWORD=test-only\n' "$P" > .env
s() { printf '\n# %s\n' "$*"; local a=$(date +%s.%N); timeout 100 bash -c "$*" 2>&1 | tail -n "${L:-5}" | cut -c1-200; echo "rc=${PIPESTATUS[0]} $(printf %.1f "$(echo "$(date +%s.%N)-$a" | bc)")s"; }
s "$C up -d"
for _ in $(seq 20); do curl -fs "localhost:$P" >/dev/null && break; sleep 1; done
s "curl -fsS localhost:$P"
s "$C exec -T db psql -U postgres -c 'create table keep(x int)'"
s "$E build -t mine:1 build"
s "$E run --rm mine:1"
s "$C down"
L=9 s "$E ps -a; $E volume ls; $E network ls"
s "$C up -d"; sleep 5
s "$C exec -T db psql -U postgres -tc 'select count(*) from keep'"
s "$C down -v"
s "$E volume ls"
s "$E system prune -af"
L=8 s "$E system df"
L=12 s "$C up -d"; sleep 3
s "curl -fsS localhost:$P"
