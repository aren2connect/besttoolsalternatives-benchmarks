# The version that is really running, not the one in the compose file.
. ~/b/lib.sh
case $1 in plausible) curl -s localhost:8000/api/system/health/ready >/dev/null; docker inspect -f '{{.Config.Image}}' plausible-plausible-1 | sed 's/.*://';;
umami) dc umami exec -T umami node -p 'require("./package.json").version' 2>/dev/null || docker inspect -f '{{.Config.Image}}' umami-umami-1 | sed 's/.*://';;
matomo) dc matomo exec -T app grep -oP "VERSION = '\K[^']+" core/Version.php; esac
