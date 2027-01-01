"""Test 7: reboots the server and measures, from another computer, how long the web page is away.
usage: t7_reboot.py <address> <mode> <policy> <service yes|no> <times> <result file> -- <ssh command and options...>"""
import sys, json, time, subprocess, threading, urllib.request, datetime
i = sys.argv.index('--'); ip, mode, policy, service, times, out = sys.argv[1:i]; SSH = sys.argv[i+1:]
ENGINE = {'docker-root': 'sudo docker', 'docker-rootless': 'DOCKER_HOST=unix:///run/user/$(id -u)/docker.sock docker', 'podman-root': 'sudo podman', 'podman-rootless': 'podman', 'nerdctl-root': 'sudo nerdctl', 'nerdctl-rootless': 'nerdctl'}[mode]
def sh(c, t=60):
    try: return subprocess.run(SSH+[c], capture_output=True, text=True, timeout=t, stdin=subprocess.DEVNULL).stdout.strip()
    except subprocess.TimeoutExpired: return ''
def web():
    try: return urllib.request.urlopen(f'http://{ip}:8080', timeout=.5).status == 200
    except Exception: return False
prep = sh(f'bash ~/b/scripts/t7_prep.sh {mode}', 120); print(prep, flush=True)
if 'STILL' in prep: sys.exit(1)
if mode.startswith('podman'):
    sh(('sudo systemctl ' if mode.endswith('root') and not mode.endswith('less') else 'systemctl --user ')+('enable' if service == 'yes' else 'disable')+' podman-restart.service')
for n in range(1, int(times)+1):
    for tries in range(1, 7):  # nerdctl sometimes does not start all five right after a cleanup; we count the attempts
        before = sh(f'MODE={mode} bash ~/b/scripts/t7_up.sh {policy}', 120).split('\n')[-1]
        if before == ('1 running' if policy == 'quadlet' else '5 running'): break
        print(f'start failed: {before}', flush=True)
    else: sys.exit('gave up')
    boot = sh('cat /proc/sys/kernel/random/boot_id'); t0 = time.monotonic(); st = {'down': None, 'back': None, 'stop': None, 'ssh': None}
    def poll():
        while not st['back'] and time.monotonic()-t0 < 240 and not st.get('end'):
            ok = web(); now = time.monotonic()-t0
            if not ok and st['down'] is None: st['down'] = now
            if ok and st['down'] is not None: st['back'] = now
            time.sleep(.1)
    th = threading.Thread(target=poll); th.start()
    sh('sudo systemctl reboot', 15)
    while time.monotonic()-t0 < 240:
        r = sh('cat /proc/sys/kernel/random/boot_id; cut -d" " -f1 /proc/uptime', 8).split('\n')
        if len(r) == 2 and r[0] != boot: st['ssh'] = time.monotonic()-t0; st['stop'] = st['ssh']-float(r[1]); break
        time.sleep(.3)
    end = time.monotonic()+40
    while not st['back'] and time.monotonic() < end: time.sleep(.5)
    st['end'] = True; th.join(); time.sleep(8)
    run = sh(ENGINE+' ps -q | wc -l'); r1 = lambda x: None if x is None else round(x, 1)
    line = json.dumps({'mode': mode, 'policy': policy, 'restart_service': service, 'round': n, 'start_attempts': tries, 'before': before, 'running_after': int(run or -1), 'shutdown_seconds': r1(st['stop']), 'web_down_after': r1(st['down']), 'web_back_after': r1(st['back']), 'at': datetime.datetime.now().astimezone().isoformat(timespec='seconds')})
    print(line, flush=True); open(out, 'a').write(line+'\n')
