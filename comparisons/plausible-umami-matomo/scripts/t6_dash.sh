# 1,000-view "small" dataset (counting test, today) and dashboards of it; 5 first openings, each after a restart, plus a second opening.
. ~/b/lib.sh; V=(plausible umami matomo); D=$1; P=$2
arch(){ [ $1 = matomo ] && { a=$(now); dc matomo exec -T -u www-data app ./console core:archive --force-idsites=1 > ~/b/r/archive-$D.log 2>&1; echo "{\"dataset\":\"$D\",\"archive_s\":$(since $a),\"exit\":$?}" | tee -a $R/6-archive.jsonl; }; }
if [ $D = small ]; then for t in ${V[@]}; do fresh $t; pwrun /t/visit.py $t 90.1 >/dev/null; settled $t; arch $t; save $t small; done; fi
for r in 1 2 3 4 5; do for k in 0 1 2; do t=${V[$(((k+r-1)%3))]}; [ $r = 1 ] && { stop_all; restore $t $D; }; stop_all; up $t >/dev/null; sleep 10
 for q in $P $([ $t = matomo ] && [ $D = big ] && echo month); do x=$(pwrun /t/dash.py $t $q 2 $([ $r = 5 ] && echo shot-$D-$q) 2>&1 | tail -1); echo "{\"tool\":\"$t\",\"run\":$r,\"dataset\":\"$D\",\"period\":\"$q\",\"mem_mb\":$(mem $t),\"disk_mb\":$(disk $t),\"dash\":$x}" | tee -a $R/6-dash.jsonl; done; done; done
