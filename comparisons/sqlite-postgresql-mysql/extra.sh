#!/bin/bash
# Additional tests, see plan-extra.md. Run ./run.sh smoke once first: it installs everything and builds bench.bin.
#   ./extra.sh crash | power-write | power-check | backup | migrate | report | memory | large
# REPS=1 POSTS=2000 ./extra.sh ...   for a quick try
set -euo pipefail
cd "$(dirname "$0")"
REPS=${REPS:-5}; POSTS=${POSTS:-100000}; DATA=$HOME/benchdata; T=${1:?}; shift
OUT=${OUT:-results/$(date +%Y-%m-%d)-extra}; mkdir -p "$OUT" "$DATA"; R=$OUT/$T.jsonl
[ -f ~/.bench-pw ] || (umask 077; od -An -N16 -tx1 /dev/urandom | tr -d ' \n' > ~/.bench-pw)   # throwaway, local only
PW=$(cat ~/.bench-pw); export PGPASSWORD=$PW MYSQL_PWD=$PW
SQ="_journal_mode=WAL&_synchronous=FULL&_busy_timeout=10000&_txlock=immediate"
# MySQL: use the collation of the server; the Go driver picks another one, and then MySQL skips the JSON index
dsn(){ case $1 in sqlite*) echo "file:$DATA/${2:-app}.db?$SQ";; postgres) echo "postgres://bench:$PW@127.0.0.1:5432/${2:-bench}?sslmode=disable";;
  mysql) echo "bench:$PW@tcp(127.0.0.1:3306)/${2:-bench}${MYOPT:-?collation=utf8mb4_0900_ai_ci}";; esac; }
b(){ local d=$1; shift; local x=(); [[ $d = *-queue ]] && x=(-queue); ./bench.bin -db "${d%-queue}" "${x[@]}" -dsn "$(dsn "$d" "${DB:-}")" -posts "$POSTS" "$@"; }
rec(){ tee -a "$R"; }
up(){ sudo systemctl stop postgresql mysql
  case $1 in postgres) sudo systemctl start postgresql; until pg_isready -q -h 127.0.0.1; do sleep 0.2; done;; mysql) sudo systemctl start mysql;; esac; }
all(){ sudo systemctl start postgresql mysql; until pg_isready -q -h 127.0.0.1; do sleep 0.2; done; }
now(){ date +%s.%N; }
since(){ awk -v a="$1" -v b="$(now)" 'BEGIN{printf "%.3f", b-a}'; }
my(){ mysql -h 127.0.0.1 -u bench "$@"; }
pg(){ psql -h 127.0.0.1 -U bench -v ON_ERROR_STOP=0 "$@"; }
newdb(){ # recreate database $2 (default bench) for server $1
  case $1 in
    sqlite*) rm -f "$DATA/${2:-app}".db*;;
    postgres) sudo -u postgres psql -q <<<"DROP DATABASE IF EXISTS ${2:-bench}; DO \$\$BEGIN CREATE ROLE bench; EXCEPTION WHEN duplicate_object THEN END\$\$; ALTER ROLE bench LOGIN PASSWORD '$PW'; CREATE DATABASE ${2:-bench} OWNER bench;";;
    mysql) sudo mysql -e "DROP DATABASE IF EXISTS ${2:-bench}; CREATE DATABASE ${2:-bench}; CREATE USER IF NOT EXISTS bench@'127.0.0.1', bench@localhost; ALTER USER bench@'127.0.0.1' IDENTIFIED BY '$PW', bench@localhost IDENTIFIED BY '$PW'; GRANT ALL ON *.* TO bench@'127.0.0.1', bench@localhost;";;
  esac; }
integrity(){ # database $1, name $2, prints ok or the problem
  case $1 in
    sqlite) sqlite3 "$DATA/${2:-app}.db" "PRAGMA integrity_check" 2>&1 | head -3 | paste -sd' ' || true;;
    postgres) sudo -u postgres /usr/lib/postgresql/18/bin/pg_amcheck --install-missing --heapallindexed -d "${2:-bench}" >/tmp/amcheck 2>&1 && echo ok || head -c 200 /tmp/amcheck | tr '\n"' '  ';;
    mysql) sudo mysqlcheck --extended "${2:-bench}" 2>&1 | grep -v 'OK$' | head -c 200 | tr '\n"' '  ' | grep . || echo ok;;
  esac; }
rot(){ local n=$1; shift; local a=("$@"); n=$((n % $#)); echo "${a[@]:n}" "${a[@]:0:n}"; }

case $T in
crash)
  all; for d in postgres mysql; do newdb $d; done; newdb sqlite crash
  for r in $(seq "$REPS"); do for d in $(rot "$r" sqlite postgres mysql); do
    DB=; [ $d = sqlite ] && DB=crash
    up $d; b $d -mode crashinit -clients 8
    b $d -mode crash -clients 8 > /tmp/ack 2>/tmp/ack.err & sleep $((3 + r))
    case $d in sqlite) pkill -9 -f 'bench.bin.*-mode crash ';; postgres) sudo pkill -9 -u postgres;; mysql) sudo systemctl kill -s KILL mysql;; esac
    wait || true; sleep 0.3; s=$(now)
    case $d in postgres) sudo systemctl start postgresql@18-main; until pg -d bench -Atqc 'SELECT 1' >/dev/null 2>&1; do sleep 0.02; done;;
      mysql) sudo systemctl start mysql; until my bench -Ne 'SELECT 1' >/dev/null 2>&1; do sleep 0.02; done;;
      sqlite) sqlite3 "$DATA/crash.db" 'SELECT COUNT(*) FROM crash_count' >/dev/null;; esac
    t=$(since "$s"); b $d -mode crashcheck -label "rep$r" < /tmp/ack | jq -c --arg t "$t" --arg i "$(integrity $d $DB)" '. + {recovery_s: ($t|tonumber), integrity: $i}' | rec
  done; done;;
power-write)   # prints every confirmed row; capture this outside the VM, then switch the VM off hard
  all; for d in sqlite postgres mysql; do DB=; [ $d = sqlite ] && DB=crash; b $d -mode crashinit -clients 8; done
  for d in sqlite postgres mysql; do DB=; [ $d = sqlite ] && DB=crash; b $d -mode crash -clients 8 & done; wait;;
power-check)   # stdin: the captured list
  all; cat > /tmp/ack
  for d in sqlite postgres mysql; do DB=; [ $d = sqlite ] && DB=crash
    b $d -mode crashcheck -label "${1:-}" < /tmp/ack | jq -c --arg i "$(integrity $d $DB)" '. + {integrity: $i}' | rec; done;;
backup)
  all; for d in sqlite postgres mysql; do newdb $d; b $d -mode load >/dev/null; done
  for r in $(seq "$REPS"); do for m in $(rot "$r" sqlite-backup sqlite-vacuum sqlite-cp postgres mysql); do
    d=${m%%-*}; up $d
    for load in calm full; do
      rate=0; [ $load = calm ] && rate=200
      base=$(b $d -mode run -clients 4 -writes 10 -secs 10 -warm 2 -rate $rate -seed "$r")
      rm -f /tmp/stop /tmp/bk* "$DATA"/copy.db*
      b $d -mode run -clients 4 -writes 10 -secs 900 -warm 2 -rate $rate -seed "$r" -stop /tmp/stop > /tmp/during & sleep 4
      Q="SELECT COUNT(*) FROM comments"
      case $d in sqlite) n0=$(sqlite3 "$DATA/app.db" "$Q");; postgres) n0=$(pg -d bench -Atqc "$Q");; mysql) n0=$(my bench -Ne "$Q");; esac
      s=$(now); rc=0; f=/tmp/bk
      case $m in
        sqlite-backup) f=$DATA/copy.db; timeout 120 sqlite3 "$DATA/app.db" ".timeout 10000" ".backup $f" 2>/tmp/bk.err || rc=$?;;
        sqlite-vacuum) f=$DATA/copy.db; timeout 120 sqlite3 "$DATA/app.db" ".timeout 10000" "VACUUM INTO '$f'" 2>/tmp/bk.err || rc=$?;;
        sqlite-cp) f=$DATA/copy.db; cp "$DATA/app.db" "$f" || rc=$?;;
        postgres) timeout 120 pg_dump -h 127.0.0.1 -U bench -Fc bench > $f 2>/tmp/bk.err || rc=$?;;
        mysql) timeout 120 mysqldump -h 127.0.0.1 -u bench --single-transaction --no-tablespaces bench > $f 2>/tmp/bk.err || rc=$?;;
      esac
      t=$(since "$s"); touch /tmp/stop; wait || true
      size=$(stat -c %s $f 2>/dev/null || echo 0); v='{}'; i=none; rt=null
      if [ $rc = 0 ]; then s=$(now)
        case $d in postgres) newdb $d copy; pg_restore -h 127.0.0.1 -U bench -d copy $f || rc=90;; mysql) newdb $d copy; my copy < $f || rc=90;; esac
        rt=$(since "$s"); i=$(integrity $d copy); v=$(DB=copy; b $d -mode verify 2>&1 || true); jq -e . >/dev/null 2>&1 <<<"$v" || v=$(jq -Rn --arg e "$v" '{error:$e}')
      fi
      jq -cn --arg m $m --arg l $load --arg r "rep$r" --argjson rc $rc --argjson t "$t" --argjson rt "$rt" --argjson size "$size" --argjson n0 "$n0" --arg i "$i" --argjson v "$v" --argjson base "$base" --slurpfile dur /tmp/during --arg err "$(head -c 200 /tmp/bk.err 2>/dev/null || true)" \
        '{mode:"backup",method:$m,load:$l,label:$r,exit:$rc,seconds:$t,restore_s:$rt,bytes:$size,comments_before:$n0,restored:$v,integrity:$i,error:$err,without:($base|{tps,errors,write_ms,read_ms}),during:($dur[0]|{secs,tps,errors,write_ms,read_ms})}' | rec
    done
  done; done; rm -f "$DATA"/copy.db* /tmp/bk*; all; newdb postgres copy; newdb mysql copy;;
migrate)
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq pgloader >/dev/null 2>&1
  all; newdb sqlite; b sqlite -mode load | rec; sqlite3 "$DATA/app.db" < migrate/odd.sql; b sqlite -mode digest -label source | rec
  sqlite3 "$DATA/app.db" .dump > /tmp/dump.sql
  for t in users posts comments; do sqlite3 -csv "$DATA/app.db" '.separator "," "\n"' "SELECT * FROM $t" > /tmp/$t.csv; done
  sql(){ local d=$1; shift; case $d in postgres) pg -d bench "$@";; mysql) my --local-infile=1 --default-character-set=utf8mb4 bench "$@";; esac; }
  ask(){ case $1 in postgres) pg -d bench -Atqc "$2" 2>&1;; mysql) my --default-character-set=utf8mb4 bench -Ne "$2" 2>&1;; esac | head -c 300 || true; }
  newrow(){ ask $1 "INSERT INTO comments (post_id, user_id, body, created_at) VALUES (1, 1, 'after migration', 1)" | tr '\n"' '  '; }
  result(){ # database, method, seconds, exit code, error file
    local dg nr; dg=$(b $1 -mode digest 2>&1 | head -1) || true; jq -e . >/dev/null 2>&1 <<<"$dg" || dg=$(jq -Rn --arg e "$dg" '{error:$e}'); nr=$(newrow $1)
    jq -cn --arg d $1 --arg m "$2" --argjson t "$3" --argjson rc $4 --argjson n "$(grep -ciE 'error|fatal' $5 || true)" --arg e "$(grep -iE 'error|fatal' $5 | head -3 | cut -c1-200)" --argjson dg "$dg" --arg nr "${nr:-ok}" --arg r "$rep" \
      '{mode:"migrate",db:$d,method:$m,label:$r,seconds:$t,exit:$rc,errors:$n,first_errors:$e,result:$dg,new_row:$nr}' | rec; }
  for r in $(seq "$REPS"); do rep=rep$r
    if [ "$r" = 1 ]; then
      newdb postgres; s=$(now); rc=0; sql postgres -q < /tmp/dump.sql >/dev/null 2>/tmp/e || rc=$?; result postgres dump "$(since $s)" $rc /tmp/e
      newdb mysql; s=$(now); rc=0; sql mysql < /tmp/dump.sql >/dev/null 2>/tmp/e || rc=$?; result mysql dump "$(since $s)" $rc /tmp/e
      newdb mysql; s=$(now); rc=0; timeout 120 mysql -h 127.0.0.1 -u bench --force bench < /tmp/dump.sql >/dev/null 2>/tmp/e || rc=$?; result mysql "dump --force, stopped after 120 s" "$(since $s)" $rc /tmp/e
    fi
    newdb postgres; s=$(now); rc=0; pgloader "sqlite://$DATA/app.db" "postgresql://bench:$PW@127.0.0.1/bench" > /tmp/e 2>&1 || rc=$?; result postgres pgloader "$(since $s)" $rc /tmp/e
    if [ "$r" = 1 ]; then sed "s/$PW/***/g; s#$HOME#~#g" /tmp/e > "$OUT/pgloader.txt"; pg -d bench -c '\d odd' -c 'TABLE odd' > "$OUT/pgloader-odd.txt" 2>&1 || true; fi
    for d in postgres mysql; do newdb $d; s=$(now); rc=0; : > /tmp/e
      sql $d < migrate/$d.sql >/dev/null 2>>/tmp/e || rc=$?
      [ $d = mysql ] && sudo mysql -e 'SET GLOBAL local_infile=1'
      for t in users posts comments; do
        case $d in postgres) sql $d -qc "\\copy $t FROM /tmp/$t.csv CSV" 2>>/tmp/e || rc=$?;;
          mysql) sql $d -e "LOAD DATA LOCAL INFILE '/tmp/$t.csv' INTO TABLE $t FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '\"' ESCAPED BY '' LINES TERMINATED BY '\n'" 2>>/tmp/e || rc=$?;; esac
      done
      for i in "posts_user ON posts (user_id, created_at)" "comments_post ON comments (post_id, created_at)"; do ask $d "CREATE INDEX $i" >> /tmp/e; done
      t=$(since $s); result $d csv "$t" $rc /tmp/e
      if [ $d = postgres ] && [ "$r" = 1 ]; then ask $d "SELECT setval(pg_get_serial_sequence('comments','id'), (SELECT MAX(id) FROM comments))" >/dev/null
        jq -cn --arg x "$(newrow $d)" '{mode:"migrate",db:"postgres",method:"csv, after resetting the id counter",new_row:(if $x=="" then "ok" else $x end)}' | rec; fi
      if [ "$r" = 1 ]; then for i in $(seq 11); do
        v=$(sqlite3 "$DATA/app.db" "SELECT id||','||quote(what)||','||quote(qty)||','||quote(price)||','||CASE WHEN '$d'='postgres' AND active IN (0,1) THEN iif(active,'true','false') ELSE active END||','||quote(born)||','||quote(note)||','||quote(data)||','||big FROM odd WHERE id=$i")
        e=$(ask $d "INSERT INTO odd VALUES ($v)"); o=$(ask $d "SELECT * FROM odd WHERE id=$i")
        jq -cn --arg d $d --arg w "$(sqlite3 "$DATA/app.db" "SELECT what FROM odd WHERE id=$i")" --arg e "$(head -1 <<<"$e")" --arg o "$o" '{mode:"odd",db:$d,value:$w,error:$e,stored:$o}' | rec; done; fi
    done
  done; rm -f /tmp/dump.sql /tmp/{users,posts,comments}.csv; sudo mysql -e 'SET GLOBAL local_infile=0';;
report)
  all; for d in sqlite postgres mysql; do newdb $d; b $d -mode load >/dev/null; b $d -mode docs | rec; done
  sudo -u postgres psql -q -d bench -c 'VACUUM ANALYZE'
  for l in plain index; do
    [ $l = index ] && for d in sqlite postgres mysql; do up $d; b $d -mode index | rec; done
    for r in $(seq "$REPS"); do for d in $(rot "$r" sqlite postgres mysql); do up $d; b $d -mode report -label $l | jq -c --arg r "rep$r" '. + {rep:$r}' | rec; done; done
  done;;
memory)
  all; for d in sqlite postgres mysql; do newdb $d; b $d -mode load >/dev/null; done
  pss(){ sudo sh -c 'for p in $(pgrep -f "$1"); do cat /proc/$p/smaps_rollup 2>/dev/null; done' _ "$1" | awk '/^Pss:/{s+=$2} END{printf "%.1f", s/1024}'; }
  for r in $(seq "$REPS"); do for d in $(rot "$r" sqlite postgres mysql); do up $d; sleep 3
    pat=$(case $d in sqlite) echo '^./bench.bin';; postgres) echo '^(postgres:|/usr/lib/postgresql/)';; mysql) echo '^/usr/sbin/mysqld';; esac)
    for c in 0 64; do
      rm -f /tmp/hold; [ -p /tmp/in ] || mkfifo /tmp/in; b $d -mode hold -clients $c < /tmp/in > /tmp/hold & exec 9>/tmp/in
      until grep -q ready /tmp/hold 2>/dev/null; do kill -0 $! || exit 1; sleep 0.1; done; sleep 1
      jq -cn --arg d $d --argjson c $c --argjson m "$(pss "$pat")" --arg r "rep$r" '{mode:"memory",db:$d,connections:$c,mb:$m,label:$r}' | rec
      exec 9>&-; wait
    done; done; done;;
json-mysql)   # repeats the MySQL index queries with the driver default collation and with the server default
  up mysql; newdb mysql copy; export DB=copy; b mysql -mode docs >/dev/null; b mysql -mode index | rec
  for r in $(seq "$REPS"); do for o in '?collation=utf8mb4_general_ci' '?collation=utf8mb4_0900_ai_ci'; do up mysql
    MYOPT=$o b mysql -mode report -label index | jq -c --arg r "rep$r" --arg o "${o#*=}" '. + {rep:$r, collation:$o}' | rec; done; done; newdb mysql copy;;
large-mysql)   # repeats the MySQL part of "large" on the data already loaded, with a 5 GB buffer pool; use the same POSTS
  printf '[mysqld]\ninnodb_buffer_pool_size = 5G\n' | sudo tee /etc/mysql/mysql.conf.d/zzz-large.cnf >/dev/null
  for r in $(seq "$REPS"); do up none; sync; echo 3 | sudo tee /proc/sys/vm/drop_caches >/dev/null; up mysql
    for w in 0 10; do for c in 1 4 64; do b mysql -mode run -clients $c -writes $w -secs 20 -warm 10 -seed "$r" -label "rep$r" | jq -c --argjson b "$(sudo mysql -Ne 'SELECT @@innodb_buffer_pool_size')" '. + {buffer_pool:$b}' | rec; done; done; done
  sudo rm /etc/mysql/mysql.conf.d/zzz-large.cnf;;
large)
  for d in ${DBS:-sqlite postgres mysql}; do
    up none; newdb sqlite; all; newdb postgres; newdb mysql; sudo mysql -e "SET PERSIST binlog_expire_logs_seconds=60; PURGE BINARY LOGS BEFORE NOW() - INTERVAL 1 MINUTE"; sudo fstrim /
    up $d; { [ $d != mysql ] || while sleep 30; do sudo mysql -e "FLUSH BINARY LOGS; PURGE BINARY LOGS BEFORE NOW() - INTERVAL 20 SECOND" 2>/dev/null || true; done; } & J=$!
    b $d -mode load | rec; kill $J 2>/dev/null || true; wait || true
    [ $d = postgres ] && sudo -u postgres psql -q -d bench -c 'VACUUM ANALYZE' -c CHECKPOINT
    size=$(case $d in sqlite) stat -c %s "$DATA/app.db";; postgres) pg -d bench -Atqc "SELECT pg_database_size('bench')";; mysql) sudo du -sb /var/lib/mysql/bench | cut -f1;; esac)
    jq -cn --arg d $d --argjson s "$size" '{mode:"size",db:$d,bytes:$s}' | rec
    for r in $(seq "$REPS"); do up none; sync; echo 3 | sudo tee /proc/sys/vm/drop_caches >/dev/null; up $d
      for w in 0 10; do for c in 1 4 64; do
        b $d -mode run -clients $c -writes $w -secs 20 -warm 10 -seed "$r" -label "rep$r" | rec
        [ $d = sqlite ] && [ $w = 10 ] && [ $c = 64 ] && b sqlite-queue -mode run -clients $c -writes $w -secs 20 -warm 10 -seed "$r" -label "rep$r" | rec
      done; done; done
  done; sudo mysql -e 'RESET PERSIST binlog_expire_logs_seconds' || true;;
*) echo "unknown test $T"; exit 1;;
esac
echo "== $T done, results in $R"
