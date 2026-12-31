# Shared helpers. Everything lives in ~/b on the test server; only one tool runs at a time.
TOOLS=${TOOLS:-"plausible umami matomo"}; R=~/b/r; mkdir -p $R
declare -A PORT=([plausible]=8000 [umami]=3000 [matomo]=8080)
declare -A HEALTH=([plausible]=/api/health [umami]=/api/heartbeat [matomo]=/index.php)
now(){ date +%s.%N; }
since(){ python3 -c "print(round($(now)-$1,2))"; }
dc(){ local t=$1; shift; (cd ~/b/$t && docker compose "$@"); }
ready(){ local a=$(now) i; for i in $(seq ${2:-600}); do curl -sf -m 5 -o /dev/null localhost:${PORT[$1]}${HEALTH[$1]} && { since $a; return 0; }; sleep .2; done; echo timeout; return 1; }
up(){ dc $1 up -d >/dev/null 2>&1; ready $1; }
stop_all(){ local t; for t in $TOOLS; do dc $t stop >/dev/null 2>&1; done; }
only(){ stop_all; up $1 >/dev/null; sleep 5; }
save(){ dc $1 stop >/dev/null 2>&1; sudo tar -C /var/lib/docker/volumes -cf ~/b/$2-$1.tar $(docker volume ls -q | grep "^$1_"); }
restore(){ dc $1 down -v >/dev/null 2>&1; dc $1 create >/dev/null 2>&1; sudo tar -C /var/lib/docker/volumes -xf ~/b/$2-$1.tar; }
fresh(){ stop_all; restore $1 base; up $1 >/dev/null; sleep 5; }
ch(){ dc plausible exec -T plausible_events_db clickhouse-client -d plausible_events_db -q "$1"; }
pg(){ dc umami exec -T db psql -U umami -At -c "$1"; }
my(){ dc matomo exec -T db sh -c 'mariadb -umatomo -p$MARIADB_PASSWORD matomo -N' <<< "$1"; }
views(){ case $1 in
 plausible) ch "select countIf(name='pageview') from events_v2";;
 umami) pg "select count(*) from website_event where event_type=1";;
 matomo) my "select count(*) from matomo_log_link_visit_action where idaction_event_category is null";; esac; }
# wait until the stored number stops changing (write buffers), then print it
settled(){ local a=-1 b; sleep 6; while b=$(views $1); [ "$a" != "$b" ]; do a=$b; sleep 3; done; echo $b; }
pwrun(){ docker run --rm --network host --ipc host -v ~/b/t:/t pw python "$@"; }
mem(){ local c s=0 v; for c in $(dc $1 ps -q); do v=$(docker inspect -f '{{.Id}}' $c); v=/sys/fs/cgroup/system.slice/docker-$v.scope; s=$((s+$(cat $v/memory.current)-$(awk '$1=="inactive_file"{print $2}' $v/memory.stat))); done; echo $((s/1048576)); }
disk(){ sudo du -scm $(docker volume ls -q | grep "^$1_" | sed 's#^#/var/lib/docker/volumes/#') | tail -1 | cut -f1; }
