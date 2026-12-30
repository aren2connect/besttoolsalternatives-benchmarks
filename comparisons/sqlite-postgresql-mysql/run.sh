#!/bin/bash
# Runs the comparison on a disposable Ubuntu VM. Needs sudo without a password.
# It replaces the "bench" database and user, and restarts PostgreSQL and MySQL.
#   ./run.sh smoke    seconds, only checks that everything works
#   ./run.sh pilot    short stability check
#   ./run.sh full     longer runs, more repeats
set -euo pipefail
cd "$(dirname "$0")"
case "${1:-pilot}" in
  smoke) REPS=1 SECS=1 WARM=1 RSECS=1 CLIENTS="1 4" POSTS=2000 FIO=1;;
  pilot) REPS=3 SECS=3 WARM=1 RSECS=3 CLIENTS="1 16" POSTS=20000 FIO=4;;
  full)  REPS=5 SECS=20 WARM=5 RSECS=8 CLIENTS="1 4 16 64" POSTS=100000 FIO=8;;
  *) echo "usage: $0 smoke|pilot|full"; exit 1;;
esac
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq postgresql mysql-server sqlite3 libsqlite3-dev golang-go gcc fio jq >/dev/null

OUT=results/$(date +%Y-%m-%d-%H%M)-${1:-pilot}; mkdir -p "$OUT"; R=$OUT/runs.jsonl
DATA=$HOME/benchdata; mkdir -p "$DATA"
# local throwaway password, never written to the results
PW=$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')

# system SQLite library, so all three come from the same distribution
[ -f dbbench/go.mod ] || (cd dbbench && go mod init dbbench >/dev/null 2>&1 && go mod tidy)
(cd dbbench && CGO_ENABLED=1 go build -tags libsqlite3 -o ../bench.bin .)

sudo systemctl stop postgresql mysql
sudo install -m 644 config/postgresql.conf /etc/postgresql/18/main/conf.d/bench.conf
sudo install -m 644 config/mysql.cnf /etc/mysql/mysql.conf.d/zz-bench.cnf

{ . /etc/os-release; echo "$PRETTY_NAME, kernel $(uname -r)"; lscpu | grep -E 'Model name|^CPU\(s\)'; free -h | sed -n 2p
  psql --version; mysql --version; sqlite3 --version; go version; } > "$OUT/system.txt"
cp -r config "$OUT/"

SQLITE_DSN="file:$DATA/app.db?_journal_mode=WAL&_synchronous=FULL&_busy_timeout=10000&_txlock=immediate"
PG_DSN="postgres://bench:$PW@127.0.0.1:5432/bench?sslmode=disable"
MY_DSN="bench:$PW@tcp(127.0.0.1:3306)/bench"
dsn(){ case $1 in sqlite*) echo "$SQLITE_DSN";; postgres) echo "$PG_DSN";; mysql) echo "$MY_DSN";; esac; }
# only the database under test is running
up(){
  sudo systemctl stop postgresql mysql
  case $1 in
    postgres) sudo systemctl start postgresql; until pg_isready -q -h 127.0.0.1; do sleep 0.5; done;;
    mysql) sudo systemctl start mysql; until sudo mysqladmin ping >/dev/null 2>&1; do sleep 0.5; done;;
  esac
}
# "sqlite-queue" is the same SQLite file, but the app lets writers take turns
run(){
  local extra=(); [[ $1 = *-queue ]] && extra=(-queue)
  ./bench.bin -db "${1%-queue}" "${extra[@]}" -dsn "$(dsn "$1")" -posts $POSTS "${@:2}" | tee -a "$R"
}

# 4 KiB write + fdatasync, one writer: how fast is safe storage at this moment?
storage(){
  sudo systemctl stop postgresql mysql
  fio --name=sync --filename="$DATA/fio" --size=256M --bs=4k --rw=write --ioengine=sync --fdatasync=1 \
      --runtime=$FIO --time_based --output-format=json > "$OUT/fio-$1.json"
  rm -f "$DATA/fio"; sed -i "s#$HOME#~#g" "$OUT/fio-$1.json"
  jq -r '.jobs[0] | "storage: iops \(.write.iops|floor)  sync p50 \(.sync.lat_ns.percentile["50.000000"]/1e6) ms  p99 \(.sync.lat_ns.percentile["99.000000"]/1e6) ms"' "$OUT/fio-$1.json"
}

echo "== load"
rm -f "$DATA"/app.db*
run sqlite -mode load
up postgres
sudo -u postgres psql -q -v ON_ERROR_STOP=1 <<SQL
DROP DATABASE IF EXISTS bench;
DROP ROLE IF EXISTS bench;
CREATE ROLE bench LOGIN PASSWORD '$PW';
CREATE DATABASE bench OWNER bench;
SQL
run postgres -mode load
sudo -u postgres psql -q -d bench -c 'VACUUM ANALYZE' -c CHECKPOINT
up mysql
sudo mysql <<SQL
DROP DATABASE IF EXISTS bench;
DROP USER IF EXISTS bench@'127.0.0.1', bench@localhost;
CREATE USER bench@'127.0.0.1' IDENTIFIED BY '$PW', bench@localhost IDENTIFIED BY '$PW';
CREATE DATABASE bench;
GRANT ALL ON bench.* TO bench@'127.0.0.1', bench@localhost;
SQL
run mysql -mode load

# the settings that decide whether a comparison is fair, as reported by the servers
{ up postgres; sudo -u postgres psql -At -c "SELECT name||'='||setting FROM pg_settings WHERE name IN ('fsync','synchronous_commit','full_page_writes','shared_buffers','wal_sync_method','max_connections')"
  up mysql; sudo mysql -N -e "SHOW GLOBAL VARIABLES WHERE Variable_name IN ('innodb_flush_log_at_trx_commit','sync_binlog','innodb_buffer_pool_size','innodb_flush_method','innodb_doublewrite','log_bin','transaction_isolation')"
} > "$OUT/settings.txt"

echo "== runs"
ORDER=(sqlite sqlite-queue postgres mysql)
for rep in $(seq $REPS); do
  storage "$rep" | tee -a "$OUT/storage.txt"
  for w in 0 10 100; do
    for d in "${ORDER[@]}"; do
      up "$d"
      secs=$SECS; [ $w = 0 ] && secs=$RSECS   # reads do not depend on the disk
      for c in $CLIENTS; do
        run "$d" -mode run -clients "$c" -writes $w -secs $secs -warm $WARM -seed "$rep" -label "rep$rep"
      done
    done
  done
  ORDER=("${ORDER[@]:1}" "${ORDER[0]}")   # rotate the order each repeat
done
sudo systemctl stop postgresql mysql

echo "== median tps (min-max), median p99 and worst case (writes, or reads when read-only)"
jq -rs 'def med: sort | .[(length/2|floor)];
  map(select(.mode=="run")) | group_by([.write_pct,.clients,.db])[] |
  "\(.[0].write_pct)% writes  \(.[0].clients) clients  \(.[0].db): \(map(.tps)|med|round) (\(map(.tps)|min|round)-\(map(.tps)|max|round))  p99 \(map((.write_ms // .read_ms).p99)|med) ms  max \(map((.write_ms // .read_ms).max)|max) ms  errors \(map(.errors)|add)"' \
  "$R" | tee "$OUT/summary.txt"
echo "results in $OUT"
