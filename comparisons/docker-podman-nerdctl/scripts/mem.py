"""Memory of the container program itself: PSS (shared memory counted once) of its processes, in MB. Containers are left out."""
import os, json, re, sys
NAMES = re.compile(r'^(dockerd|containerd|containerd-shim.*|docker-proxy|docker|buildkitd|runc|conmon|podman|pasta.*|passt.*|slirp4netns|rootlesskit.*|rootlessport.*|aardvark-dns|catatonit|nerdctl|fuse-overlayfs|exe|bypass4netns)$')
tot = {}; n = {}
for p in filter(str.isdigit, os.listdir('/proc')):
    try:
        a = open(f'/proc/{p}/cmdline', 'rb').read().split(b'\0')[0].decode().split('/')[-1] or open(f'/proc/{p}/comm').read().strip()
        c = open(f'/proc/{p}/comm').read().strip()
        k = c if NAMES.match(c) else a
        if not NAMES.match(k): continue
        s = int(re.search(r'^Pss:\s+(\d+)', open(f'/proc/{p}/smaps_rollup').read(), re.M)[1])
        k = 'containerd-shim' if k.startswith('containerd-s') else k
        tot[k] = tot.get(k, 0) + s; n[k] = n.get(k, 0) + 1
    except (FileNotFoundError, ProcessLookupError, TypeError): pass
avail = int(re.search(r'MemAvailable:\s+(\d+)', open('/proc/meminfo').read())[1])
print(json.dumps({'mb': round(sum(tot.values())/1024, 1), 'by_process': {k: [n[k], round(v/1024, 1)] for k, v in sorted(tot.items())}, 'mem_available_mb': round(avail/1024)}))
