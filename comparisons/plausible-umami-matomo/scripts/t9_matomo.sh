# Test 9 for Matomo again (first attempt stopped halfway the installation of the old version).
. ~/b/lib.sh; cd ~/b; stop_all; bash tags.sh old; dc matomo down -v >/dev/null 2>&1; up matomo; sleep 15; pwrun /t/setup.py matomo
dc matomo exec -T -u www-data app ./console config:set 'General.proxy_client_headers=["HTTP_X_FORWARDED_FOR"]' 'General.enable_browser_archiving_triggering=0' | tail -1
python3 load.py matomo 20 50 1; echo "stored $(settled matomo) version $(bash version.sh matomo)"; save matomo old; TOOLS=matomo bash t9_upgrade.sh
