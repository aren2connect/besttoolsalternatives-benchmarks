#!/bin/bash
# Test 11: logs, per container and for a whole Compose project.
. "$(dirname "$0")/lib.sh"; clean; o() { out 11-logs.jsonl "$@"; }
# a. limit of 2 x 1 MB: write 100,000 numbered lines in 10 steps and count after each step what "logs" still shows
$E run -d --name lim --log-driver json-file --log-opt max-size=1m --log-opt max-file=2 $ALPINE sh -c 'i=0; while [ $i -lt 100000 ]; do i=$((i+1)); echo "line-$i 01234567890123456789012345678901234567"; [ $((i%10000)) = 0 ] && sleep 3; done; exec sleep 1000' >/dev/null
# b. no limit set: 200,000 lines of 50 bytes (10 MB)
$E run -d --name nolim $ALPINE sh -c 'yes 0123456789012345678901234567890123456789012345678 | head -n 200000; exec sleep 1000' >/dev/null
k=(); f=(); for i in $(seq 14); do $E logs lim >/tmp/l-$MODE 2>&1; k+=($(grep -c '^line-' /tmp/l-$MODE)); f+=($(grep -o '^line-[0-9]*' /tmp/l-$MODE | tail -1 | cut -d- -f2)); sleep 2.3; done
o --arg k "${k[*]}" --arg f "${f[*]}" '{test:"limit 2 x 1 MB",lines_kept:($k|split(" ")|map(tonumber)),newest_line:($f|split(" ")|map(tonumber))}'
o --arg d "$($E inspect -f '{{.HostConfig.LogConfig.Type}}' nolim 2>&1 | tail -1)" --argjson n $($E logs nolim 2>&1 | wc -l) '{test:"no limit",driver:$d,lines_kept:$n,lines_written:200000}'; clean
# c. a Compose project
d=/tmp/t11-$MODE-$ROUND; cp -r "$HERE/../pilot/project" $d; cd $d; printf 'WEB_PORT=8080\nDB_PASSWORD=test-only\n' > .env
$C up -d >/dev/null 2>&1 </dev/null; for _ in $(seq 40); do curl -fs $IP:8080 >/dev/null && break; sleep .5; done; sleep 2
c=$($E ps --format '{{.Names}}' | grep count); w=$($E ps --format '{{.Names}}' | grep web)
o --argjson n $($E logs $c 2>&1 | grep -c line-) '{test:"known number, 1000",found:$n}'; $E restart $c >/dev/null 2>&1; sleep 2
o --argjson n $($E logs $c 2>&1 | grep -c line-) '{test:"after restart, 2000",found:$n}'
o --argjson n $($E logs --tail 5 $c 2>&1 | wc -l) '{test:"container --tail 5",lines:$n}'
sleep 3; curl -s "$IP:8080/since-test" >/dev/null; sleep .5; o --argjson n $($E logs --since 2s $w 2>&1 | grep -c since-test) --argjson all $($E logs --since 2s $w 2>&1 | wc -l) '{test:"container --since 2s",found:$n,lines:$all}'
fol() { timeout 5 "$@" >/tmp/f-$MODE 2>&1 </dev/null & sleep 2.5; curl -s "$IP:8080/live-$1$RANDOM" >/dev/null; wait; grep -c "/live-" /tmp/f-$MODE; }
o --argjson n $(fol $E logs -f --tail 0 $w) '{test:"container, live",found:$n}'
$C logs --tail 5 >/tmp/p-$MODE 2>&1 </dev/null; rc=$?; o --argjson rc $rc --argjson n $(wc -l </tmp/p-$MODE) --arg s "$(grep line- /tmp/p-$MODE | head -1 | sed 's/\x1b\[[0-9;]*m//g')" '{test:"project --tail 5",rc:$rc,lines:$n,example:$s}'
o --argjson n $(fol $C logs -f --tail 0) '{test:"project, live",found:$n}'
curl -s "$IP:8080/project-since" >/dev/null; sleep .5; $C logs --since 3s >/tmp/p-$MODE 2>&1 </dev/null; rc=$?; o --argjson rc $rc --argjson f $(grep -c project-since /tmp/p-$MODE) --argjson n $(wc -l </tmp/p-$MODE) --arg s "$(tail -1 /tmp/p-$MODE | cut -c1-160)" '{test:"project --since 3s",rc:$rc,found:$f,lines:$n,last:$s}'
# d. project stats
for a in "stats --no-stream" ; do x=$(timeout 10 $C $a 2>&1 </dev/null); rc=$?; o --arg a "$a" --argjson rc $rc --argjson n $(wc -l <<<"$x") --arg s "$(tail -1 <<<"$x" | cut -c1-160)" '{test:("project "+$a),rc:$rc,lines:$n,last:$s}'; done
$C down -v >/dev/null 2>&1 </dev/null; clean; rm -r $d
