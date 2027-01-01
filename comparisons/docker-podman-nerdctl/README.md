# Docker vs Podman vs nerdctl

**Question:** what is the best way to run containers on your own Linux server, for a solo developer or a small team?

Article: [besttoolsalternatives.com/docker-vs-podman](https://besttoolsalternatives.com/docker-vs-podman/)

**Versions:** Docker Engine 29.10.2 with Compose 5.8.1 (Docker's own packages); Podman 5.7.0 with podman-compose 1.5.0 (Ubuntu 26.04 packages, not the newest version); nerdctl 2.4.5 "full" with containerd 2.4.4, runc 1.6.1 and BuildKit 0.35.2.
**Server:** three identical Ubuntu 26.04 virtual machines, one per program, 4 processor cores, 8 GB of memory, SATA SSD mirror, on a home server that also runs other services. Only one was switched on at a time. Tested on 31 December 2026 and 1 January 2027.

There are six modes: every program with root and without (`docker-root`, `docker-rootless`, and so on). As normally installed, that is `docker-root`, `podman-rootless` and `nerdctl-root`.

## Tests and results

| Test | Script | Result file | Runs |
|---|---|---|---|
| 1. Installation | `install.sh` | `1-install.jsonl` | 3 |
| 2. Memory with 0, 1, 10 and 30 containers | `perf.sh`, `mem.py` | `2-memory.jsonl` | 5 |
| 2b. The same with 30 containers in one shared network | `t2b_network.sh` | `2b-memory-network.jsonl` | 5 |
| 3. Starting and stopping | `perf.sh` | `3-start.jsonl` | 5 series of 20, and 5 × 30 at once |
| 4. Building an image | `perf.sh` | `4-build.jsonl` | 5 |
| 5. Disk and network | `perf.sh` | `5-disk.jsonl`, `5-network.jsonl` | 5 |
| 6. Ten existing Compose projects | `t6_fetch.sh`, `t6_compose.sh` | `6-compose.jsonl` | 1 and a check |
| 7. Reboot of the server | `t7_*.sh`, `t7_reboot.py` | `7-reboot.jsonl`, `7b-first-reboot.jsonl` | at least 5 per situation |
| 8. Background program crashes or is updated | `t8_crash.sh` | `8-crash.jsonl`, `8b-live-restore.jsonl` | 5 |
| 9. Rights | `t9_rights.sh` | `9-rights.jsonl` | 1 and a check |
| 10. Forty Docker commands | `t10_commands.sh`, `commands.txt` | `10-commands.jsonl` | 1 and a check |
| 10b. What the cleanup command deletes | `t10b_prune.sh` | `10b-prune.jsonl` | 2 |
| 11. Logs | `t11_logs.sh` | `11-logs.jsonl`, `extra.jsonl` | 1 and a check |
| 12. Statistics | `t12_stats.sh` | `12-stats.jsonl` | 5 |
| 13. Daily use: changing an image or a setting | `t13_daily.sh` | `13-daily.jsonl` | 1 or 4, see below |

Test 2 also has five runs with 30 containers that each publish a port (`with_ports`). The article and the chart use the runs without ports. Test 13 has one run for Docker without root and for Podman with root, and four for the other modes.

The article shows medians, or the lowest and highest value. `make-charts.py` draws the charts from these files, each in a wide version and a narrow one for phones (`-mobile`). Exact versions are in `results/versions.txt`. The scripts expect this folder's contents in `~/b` on a test server. They delete **all** containers, images and volumes and reboot the server, so never run them on a server you use.

The files of the ten projects are not in this repository, because every project has its own license. `t6_fetch.sh` downloads them at the exact versions we tested; run it first.

In test 6, `plain` is the makers' file with only the settings their manual asks for. `fixed` has the changes listed in `fix()` in the script: full image names, port 8088 in place of 80 without root, and the path of the program's own socket.

## What went wrong, and what to know

1. **First speed round:** the results without root could not be saved. We threw the round away and repeated all five.
2. **Installation, round 2:** an automatic Ubuntu update ran during Docker without root. Its disk use (117 MB) is not valid. The updates were off for all later tests.
3. **Tests 9, 10, 11 and 13:** round 1 was a try-out in which we still repaired our scripts. The results start at round 2.
4. **Download limit:** Docker Hub allows 100 downloads per hour. Runs that hit this limit were invalid and were repeated. n8n's own image server also refused the download under Podman, in all attempts. For the `fixed` runs of n8n we therefore fetched the same version from Docker Hub beforehand.
5. **Reboots:** in the first attempt, containers of another mode kept the port occupied. Later, the version without root kept using an old Compose file with another restart setting. We repeated those runs with a check on the setting.
6. **nerdctl just after a cleanup** sometimes started only two or three of the five containers. In the reboot test we tried again, up to six times, and counted that in `start_attempts`.
   In 2 of 8 reboots with nerdctl without root, no container came back. The system log of the second one says `unable to apply apparmor profile "nerdctl-default": profile not loaded`: nerdctl with root had loaded that profile on the same server, and it was gone after the reboot. Four more reboots, without containers of root just before, all went well (`7b-first-reboot.jsonl`).
7. **Paperless-ngx** did not start at first, because we had not filled in the secret key that its manual asks for. We repeated it.
8. **podman-compose** keeps waiting when an image could not be downloaded. We stopped after 5 minutes, so `rc` 124 means "stopped by us".
9. **Short image names:** Podman accepts `nginx` if that image is already on the server. We therefore removed all images before every `plain` round.
10. **Full disk:** the disk of the Docker server was full during test 6 without root. We removed images and repeated the three projects that failed because of it.
11. **Disk test inside a container:** without `--rm`, because Podman does not wait for the disk with that option, which gave impossibly high speeds.
12. **Not measured, for lack of time:** test 6 for Podman with root and nerdctl without root.
13. **Test 13, extra runs:** we added rounds 3 to 5 for Docker with root and Podman without root at night. The first attempt was invalid, because a media server on the same machine was very busy. We repeated it when it was quieter, although not as quiet as during the day.
14. `pilot/` contains trial runs, not results.
