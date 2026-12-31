# Installs the three tools with the makers' compose files, pins versions, creates one test site in each.
. ~/b/lib.sh; cd ~/b
printf 'BASE_URL=http://localhost:8000\nSECRET_KEY_BASE=%s\nHTTP_PORT=8000\n' "$(openssl rand -base64 48)" > plausible/.env
printf 'services:\n  plausible:\n    ports:\n      - 8000:8000\n' > plausible/compose.override.yml
sed -i 's/umami:latest/umami:3.5.1/; s/replace-me-with-a-64-character-hex-string/${TWO_FACTOR_ENCRYPTION_KEY}/' umami/docker-compose.yml
printf 'APP_SECRET=%s\nTWO_FACTOR_ENCRYPTION_KEY=%s\n' $(openssl rand -hex 32) $(openssl rand -hex 32) > umami/.env
sed -i 's/image: matomo$/image: matomo:6.0.1-apache/; s/mariadb:lts/mariadb:12.3.4/' matomo/compose.yml
printf 'MARIADB_PASSWORD=%s\nMARIADB_ROOT_PASSWORD=%s\n' $(openssl rand -hex 16) $(openssl rand -hex 16) > matomo/.env
echo "Tp-$(openssl rand -hex 12)" > t/pw.txt; echo '{}' > t/ids.json
for t in $TOOLS; do echo "$t first start: $(up $t) s"; done
pwrun /t/setup.py
M="dc matomo exec -T -u www-data app ./console"
# test only: accept fake visitor addresses. Reports are prepared by a job, as Matomo recommends.
$M config:set 'General.proxy_client_headers=["HTTP_X_FORWARDED_FOR"]' 'General.enable_browser_archiving_triggering=0' | tail -1
dc matomo exec -T app sh -c 'grep -A12 "^\[General\]" config/config.ini.php | grep -v salt'
for t in $TOOLS; do save $t base; done; ls -lh ~/b/*.tar
