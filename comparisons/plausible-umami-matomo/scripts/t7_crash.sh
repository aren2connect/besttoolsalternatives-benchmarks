# Test 7: kill every process of the tool at once while 50 views per second come in. Which confirmed views are missing afterwards?
. ~/b/lib.sh; V=(plausible umami matomo)
ids(){ case $1 in plausible) ch "select pathname from events_v2 where pathname like '/n/%'";; umami) pg "select url_path from website_event where url_path like '/n/%'";; matomo) my "select a.name from matomo_log_link_visit_action l join matomo_log_action a on a.idaction=l.idaction_url where a.name like '%/n/%'";; esac | sed 's#.*/n/##'; }
for r in $(seq ${1:-5}); do for k in 0 1 2; do t=${V[$(((k+r-1)%3))]}; [ -n "$ONLY" ] && [ "$ONLY" != $t ] && continue; fresh $t; python3 ~/b/load.py $t 10 15 1 >/dev/null
 python3 ~/b/load.py $t 50 20 $((r+40)) /tmp/ok.json > /tmp/l.json & w=$!; [ -n "$SPREAD" ] && sleep $((14+r)) || { sleep 15; sleep .$((RANDOM%10)); }; docker kill -s KILL $(dc $t ps -q) >/dev/null; wait $w
 a=$(now); dc $t up -d >/dev/null 2>&1; ready $t >/dev/null
 until x=$(python3 ~/b/load.py $t 1 1 $((r+50)) | grep -c '"confirmed": 1'); [ "$x" = 1 ]; do sleep .3; done; h=$(since $a)
 settled $t >/dev/null; ids $t > /tmp/st.txt
 python3 - $t $r $h $((r+40)) <<'P' | tee -a $R/7-crash${SPREAD:+-spread}.jsonl
import json,sys,collections
t,r,h,run=sys.argv[1:]; ok=set(json.load(open("/tmp/ok.json"))); st=collections.Counter(int(l.split("-")[1]) for l in open("/tmp/st.txt") if l.startswith(run+"-"))
miss=sorted(ok-set(st)); print(json.dumps(dict(tool=t,run=int(r),confirmed=len(ok),stored=len(st),confirmed_but_missing=len(miss),missing_range=[miss[0],miss[-1]] if miss else None,last_confirmed=max(ok),duplicates=sum(v-1 for v in st.values()),recovery_s=float(h))))
P
done; done
