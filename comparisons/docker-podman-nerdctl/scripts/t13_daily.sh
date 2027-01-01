#!/bin/bash
# Test 13: the same daily tasks with one Compose project. Writes result, time and lines of output per task.
. "$(dirname "$0")/lib.sh"; clean; $E volume prune -af >/dev/null 2>&1; d=/tmp/t13-$MODE-$ROUND; cp -r "$HERE/../pilot/project" $d; cd $d; printf 'WEB_PORT=8080\nDB_PASSWORD=test-only\n' > .env; L="$R/13-$MODE-$ROUND.log"; : >"$L"
t_() { local n=$1 t rc x; shift; t=$(now); x=$(timeout 150 bash -c "$*" 2>&1 </dev/null); rc=$?; s=$(since $t); printf '\n## %s: %s (rc=%s)\n%s\n' "$n" "$*" $rc "$x" >>"$L"
 out 13-daily.jsonl --arg t "$n" --argjson rc $rc --argjson s $s --argjson l $(grep -c . <<<"$x") '{task:$t,rc:$rc,seconds:$s,output_lines:$l}'; }
ids() { $E ps --no-trunc --format '{{.Names}} {{.ID}}' | sort; }; name() { $E ps -a --format '{{.Names}}' | grep $1; }
web() { for _ in $(seq 200); do curl -fs -m 1 $IP:8080 >/dev/null && return; sleep .1; done; return 1; }
poll() { : >/tmp/poll-$MODE; while [ -f /tmp/poll-on-$MODE ]; do curl -fs -m 0.5 -o /dev/null $IP:8080 && echo "$(now) 1" || echo "$(now) 0"; sleep .02; done >>/tmp/poll-$MODE; }
down_s() { awk '$2==0{if(!a)a=$1;b=$1} $2==1&&a&&!e{e=$1} END{printf "%.1f", a?(e>b?e:b)-a:0}' /tmp/poll-$MODE; }
t_ "start project" "$C up -d"; web; out 13-daily.jsonl --argjson rc $? '{task:"web page answers",rc:$rc}'; t_ "status of project" "$C ps"
t_ "enter container" "$E exec $(name web) nginx -v"; t_ "copy file out" "$E cp $(name web):/etc/nginx/nginx.conf /tmp/n-$MODE"
t_ "write to database" "$C exec -T db psql -U postgres -c 'create table keep(x int)'"
for k in image setting; do ids >/tmp/a-$MODE; touch /tmp/poll-on-$MODE; poll & sleep 1
 [ $k = image ] && sed -i 's/nginx:1.29-alpine/nginx:1.29.0-alpine/' compose.yml || sed -i 's/mem_limit: 128m/mem_limit: 160m/' compose.yml
 [ $k = image ] && $E pull docker.io/library/nginx:1.29.0-alpine >/dev/null 2>&1
 t_ "change $k and up" "$C up -d"; web; sleep 2; rm /tmp/poll-on-$MODE; wait; ids >/tmp/b-$MODE
 out 13-daily.jsonl --arg t "after change $k" --argjson n $(join /tmp/a-$MODE /tmp/b-$MODE | awk '$2!=$3' | wc -l) --argjson of $(wc -l </tmp/a-$MODE) --arg d "$(down_s)" --arg im "$($E inspect -f '{{.Config.Image}}' $(name web))" '{task:$t,containers_replaced:$n,of:$of,web_down_seconds:($d|tonumber),web_image:$im}'; done
t_ "disk use" "$E system df"; t_ "down" "$C down"; t_ "volume still there" "$E volume ls | grep dbdata"; t_ "start again" "$C up -d"; web; sleep 3
t_ "data still there" "$C exec -T db psql -U postgres -tc 'select count(*) from keep'"
t_ "down -v" "$C down -v"; t_ "volume is gone" "! $E volume ls | grep dbdata"; t_ "containers left" "test -z \"\$($E ps -aq)\""; rm -r $d
