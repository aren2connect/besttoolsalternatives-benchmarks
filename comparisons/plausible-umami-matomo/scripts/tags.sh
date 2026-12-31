# Switches the image tags in the compose files: tags.sh old|new
cd ~/b; P=v3.2.2; U=3.5.1; M=6.0.1-apache; [ "$1" = old ] && { P=v3.2.1; U=3.5.0; M=6.0.0-apache; }
sed -i -E "s#(community-edition:).*#\1$P#" plausible/compose.yml; sed -i -E "s#(umami-software/umami:).*#\1$U#" umami/docker-compose.yml; sed -i -E "s#(image: matomo:).*#\1$M#" matomo/compose.yml
