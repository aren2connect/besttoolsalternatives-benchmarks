# Test 8: stop, copy all data volumes, start; then delete everything, put the copy back and compare counts. 5 runs on the "$1" dataset.
. ~/b/lib.sh; V=(plausible umami matomo); D=${1:-base}; mkdir -p ~/b/bk
for r in $(seq ${2:-5}); do for k in 0 1 2; do t=${V[$(((k+r-1)%3))]}; if [ $r = 1 ]; then stop_all; restore $t $D; fi; only $t; [ $D = base ] && python3 ~/b/load.py $t 20 15 $r >/dev/null; settled $t >/dev/null; c1=$(bash ~/b/count.sh $t | md5sum); n=$(views $t); d=$(disk $t)
 a=$(now); dc $t stop >/dev/null 2>&1; b=$(now); sudo tar -C /var/lib/docker/volumes -czf ~/b/bk/$t.tgz $(docker volume ls -q | grep "^${t}_"); cp=$(since $b); up $t >/dev/null; off=$(since $a); z=$(stat -c %s ~/b/bk/$t.tgz)
 dc $t down -v >/dev/null 2>&1; a=$(now); dc $t create >/dev/null 2>&1; sudo tar -C /var/lib/docker/volumes -xzf ~/b/bk/$t.tgz; up $t >/dev/null; rs=$(since $a); c2=$(bash ~/b/count.sh $t | md5sum)
 echo "{\"tool\":\"$t\",\"run\":$r,\"dataset\":\"$D\",\"views\":$n,\"disk_mb\":$d,\"copy_s\":$cp,\"offline_s\":$off,\"backup_mb\":$((z/1048576)),\"restore_s\":$rs,\"identical\":$([ "$c1" = "$c2" ] && echo true || echo false)}" | tee -a $R/8-backup.jsonl; done; done
