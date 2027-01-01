#!/bin/bash
# Downloads the makers' files for test 6 into ../projects, at the exact versions we tested. usage: t6_fetch.sh [folder]
# We do not copy these files into this repository, because every project has its own license.
cd "$(dirname "$0")/.." && mkdir -p "${1:-projects}" && cd "${1:-projects}" || exit 1
get() { # get <folder> <repository> <commit> <path in repository>=<path here>...
  local d=$1 r=https://raw.githubusercontent.com/$2/$3 f; shift 3
  for f in "$@"; do mkdir -p "$(dirname "$d/${f#*=}")"; curl -fsSL "$r/${f%%=*}" -o "$d/${f#*=}" || echo "MISSING $d/${f#*=}"; done; }
get uptime-kuma louislam/uptime-kuma f890e8941de7c53c782f225b5ed4012b097bd699 compose.yaml=compose.yaml &
get umami umami-software/umami 71b7be542490e6b7b342e4cf6873af592fbc1833 docker-compose.yml=docker-compose.yml &
get plausible plausible/community-edition 5ce37d85f75fba08f2aeef016310f9f7abab5804 compose.yml=compose.yml clickhouse/{logs.xml=clickhouse/logs.xml,ipv4-only.xml=clickhouse/ipv4-only.xml,low-resources.xml=clickhouse/low-resources.xml,default-profile-low-resources-overrides.xml=clickhouse/default-profile-low-resources-overrides.xml} &
get paperless paperless-ngx/paperless-ngx df6617aebc560361a9ed36c97787fc16594ead69 docker/compose/{docker-compose.postgres.yml=docker-compose.postgres.yml,docker-compose.env=docker-compose.env,.env=.env} &
get miniflux miniflux/v2 562ae5fbe89db3f1e292eaa4bc56510857022a6d contrib/docker-compose/basic.yml=basic.yml &
get n8n n8n-io/n8n-hosting 3640159a23ba395d4786e33d05f58abbd397bcd2 docker-compose/withPostgres/{docker-compose.yml=docker-compose.yml,.env=.env,init-data.sh=init-data.sh} &
A="docker/awesome-compose 2fee7d3e736cd8a6576bdbc8ac8b85508b5f5959"
get nextcloud $A nextcloud-redis-mariadb/compose.yaml=compose.yaml &
get nginx-golang $A nginx-golang/{compose.yaml=compose.yaml,proxy/nginx.conf=proxy/nginx.conf,backend/Dockerfile=backend/Dockerfile,backend/go.mod=backend/go.mod,backend/go.sum=backend/go.sum,backend/main.go=backend/main.go} &
get prometheus-grafana $A prometheus-grafana/{compose.yaml=compose.yaml,grafana/datasource.yml=grafana/datasource.yml,prometheus/prometheus.yml=prometheus/prometheus.yml} &
get traefik-golang $A traefik-golang/{compose.yaml=compose.yaml,backend/Dockerfile=backend/Dockerfile,backend/main.go=backend/main.go} &
wait
