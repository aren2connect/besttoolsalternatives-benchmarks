# Test 9, part 2: upgrade with data in it. Images are already downloaded, so download time is not included.
. ~/b/lib.sh; cd ~/b; stop_all; sudo cp keep-old/ids.json keep-old/pl.json t/
for r in 1 2; do for t in $TOOLS; do stop_all; bash tags.sh old; restore $t old; up $t >/dev/null; sleep 10; v1=$(bash version.sh $t); c1=$(bash count.sh $t | md5sum); n1=$(views $t); bash tags.sh new
 a=$(now); s=$(up $t); v2=$(bash version.sh $t); extra=null
 [ $t = matomo ] && extra=$(pwrun /t/upd.py $r 2>&1 | tail -1)
 v3=$(bash version.sh $t); c2=$(bash count.sh $t | md5sum); python3 load.py $t 10 10 9 > /tmp/l.json; n2=$(settled $t); e=$(dc $t logs --since 10m 2>&1 | grep -ciE '\[error\]|fatal')
 echo "{\"tool\":\"$t\",\"run\":$r,\"from\":\"$v1\",\"after_new_image\":\"$v2\",\"to\":\"$v3\",\"restart_s\":\"$s\",\"identical\":$([ "$c1" = "$c2" ] && echo true || echo false),\"before\":$n1,\"after_100_more\":$n2,\"error_lines\":$e,\"in_app\":${extra:-null}}" | tee -a $R/9-upgrade.jsonl; done; done
bash tags.sh new; stop_all; sudo cp keep/ids.json keep/pl.json t/; for t in $TOOLS; do restore $t base; done
