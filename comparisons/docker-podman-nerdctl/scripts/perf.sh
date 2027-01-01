#!/bin/bash
# One round of tests 2 to 5 for one mode. usage: MODE=... ROUND=n perf.sh
. "$(dirname "$0")/lib.sh"
clean; $E volume create bv >/dev/null 2>&1
# 2. memory: restart the program, then 0, 1, 10 and 30 sleeping containers
case $MODE in docker-root) systemctl restart containerd docker;; docker-rootless) systemctl --user restart docker;;
 nerdctl-root) systemctl restart containerd buildkit;; nerdctl-rootless) systemctl --user restart containerd; sleep 1; systemctl --user restart buildkit;; esac
sleep 8; have=0
for n in 0 1 10 30; do
  while [ $have -lt $n ]; do have=$((have+1)); $E run -d --name m$have $ALPINE sleep 100000 >/dev/null || echo "start failed" >&2; done
  sleep 4; out 2-memory.jsonl --argjson n $n --argjson running $($E ps -q | wc -l) --argjson m "$(sudo python3 "$HERE/mem.py")" '{containers:$n,running:$running}+$m'
done; clean
# 3a. 20 times: start a small container, run nothing, remove it
$E run --rm $ALPINE true
for i in $(seq 20); do t=$(now); $E run --rm $ALPINE true; rc=$?; out 3-start.jsonl --argjson s $(since $t) --argjson rc $rc '{test:"run",seconds:$s,rc:$rc}'; done | tail -1
# 3b. 30 web servers at once, until all of them answer
t=$(now); for i in $(seq 30); do $E run -d --name w$i -p $((9000+i)):80 $NGINX >/dev/null 2>>"$R/perf-$MODE.err" & done
ok=0; for i in $(seq 30); do while :; do curl -fs -m 1 -o /dev/null $IP:$((9000+i)) && { ok=$((ok+1)); break; }; [ $(echo "$(now)-$t > 90" | bc) = 1 ] && break; sleep .02; done; done; s=$(since $t); wait
out 3-start.jsonl --argjson s $s --argjson ok $ok '{test:"30-at-once",seconds:$s,answered:$ok}'
out 2-memory.jsonl --argjson m "$(sudo python3 "$HERE/mem.py")" --argjson n $ok '{containers:$n,with_ports:true}+$m'
t=$(now); $E stop -t 10 $(for i in $(seq 30); do echo w$i; done) >/dev/null 2>&1; out 3-start.jsonl --argjson s $(since $t) '{test:"stop-30",seconds:$s}'; clean
# 4. build without and with cache
t=$(now); $E build --no-cache -t app:1 "$HERE/../build" >"$R/build-$MODE.log" 2>&1; rc=$?; out 4-build.jsonl --argjson s $(since $t) --argjson rc $rc '{cache:false,seconds:$s,rc:$rc}'
t=$(now); $E build -t app:1 "$HERE/../build" >/dev/null 2>&1; rc=$?; out 4-build.jsonl --argjson s $(since $t) --argjson rc $rc '{cache:true,seconds:$s,rc:$rc}'
# 5a. network, over the address of the VM, containers on their own network as with Compose
$E run -d --name ip --network bn -p 5201:5201 tools:1 iperf3 -s >/dev/null; $E run -d --name web --network bn -p 9080:80 $NGINX >/dev/null; sleep 2
g() { jq '.end.sum_received.bits_per_second/1e9'; }
a=$(iperf3 -J -c $IP -t 4 | g); b=$(iperf3 -J -c $IP -t 4 -R | g); c=$($E run --rm --network bn tools:1 iperf3 -J -c ip -t 4 | g)
out 5-network.jsonl --argjson a ${a:-null} --argjson b ${b:-null} --argjson c ${c:-null} '{into_gbit:$a,out_gbit:$b,between_containers_gbit:$c}'
ab -q -n 1000 -c 10 http://$IP:9080/ >/dev/null 2>&1; x=$(ab -q -n 10000 -c 10 http://$IP:9080/ 2>/dev/null)
out 5-network.jsonl --argjson rps "$(awk '/Requests per/{print $4}' <<<"$x")" --argjson p50 "$(awk '$1=="50%"{print $2}' <<<"$x")" --argjson p99 "$(awk '$1=="99%"{print $2}' <<<"$x")" --argjson f "$(awk '/Failed requests/{print $3}' <<<"$x")" '{web_requests_per_second:$rps,p50_ms:$p50,p99_ms:$p99,failed:$f}'
clean
# (the layer test runs without --rm, because Podman skips fsync for --rm containers)
# 5b. disk: small writes that must reach the disk, and large writes; in a volume, in the container layer, and on the VM itself
f() { if [ $2 = randwrite ]; then echo "fio --name=x --directory=$1 --size=32m --output-format=json --ioengine=psync --rw=randwrite --bs=4k --fsync=1 --runtime=5 --time_based"; else echo "fio --name=x --directory=$1 --size=256m --output-format=json --ioengine=psync --rw=write --bs=1m --direct=1"; fi; }
fio_() { jq -c '.jobs[0].write|{iops:.iops,mb_s:(.bw_bytes/1e6)}'; }
mkdir -p "$HERE/../fio-$M"; sync; sleep 2
for w in randwrite write; do set -- $w
 for where in volume layer vm; do case $where in volume) j=$($E run --rm -v bv:/d tools:1 $(f /d $1));; layer) j=$($E run --name fl tools:1 $(f /tmp $1)); $E rm fl >/dev/null;;  vm) j=$($(f "$HERE/../fio-$M" $1));; esac
 out 5-disk.jsonl --arg w $where --arg t $1 --argjson j "$(fio_ <<<"$j")" '{where:$w,test:$t}+$j'; rm -f "$HERE/../fio-$M"/x*; done; done
$E volume rm -f bv >/dev/null 2>&1; true
