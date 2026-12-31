# Test 9, part 1: installs the previous version of each tool, puts the same data in and saves that as "old".
. ~/b/lib.sh; cd ~/b; stop_all; mkdir -p keep; cp -n t/ids.json t/pl.json keep/
bash tags.sh old; for t in $TOOLS; do dc $t down -v >/dev/null 2>&1; echo "$t old version, first start: $(up $t) s"; done
pwrun /t/setup.py
dc matomo exec -T -u www-data app ./console config:set 'General.proxy_client_headers=["HTTP_X_FORWARDED_FOR"]' 'General.enable_browser_archiving_triggering=0' | tail -1
for t in $TOOLS; do python3 load.py $t 20 50 1; echo "$t stored $(settled $t) version $(bash version.sh $t)"; done
for t in $TOOLS; do save $t old; done; cp t/ids.json t/pl.json keep-old/ 2>/dev/null || { mkdir -p keep-old; cp t/ids.json t/pl.json keep-old/; }
bash tags.sh new; sudo cp keep/ids.json keep/pl.json t/; docker restart -t 1 site >/dev/null
