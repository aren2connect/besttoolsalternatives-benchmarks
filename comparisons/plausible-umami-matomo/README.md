# Plausible vs Umami vs Matomo

**Question:** which free, self-hosted web analytics tool suits a solo developer or a small team?

Article: [besttoolsalternatives.com/plausible-vs-umami](https://besttoolsalternatives.com/plausible-vs-umami/)

**Versions:** Plausible Community Edition 3.2.2, Umami 3.5.1, Matomo 6.0.1 with MariaDB 12.3.4.
**Server:** Ubuntu virtual machine, 4 processor cores, 8 GB of memory, SATA SSD mirror, on a home server that also runs other services. One tool ran at a time, with the makers' Docker Compose files. Tested on 30 and 31 December 2026.

## Tests and results

| Test | Script | Result file | Runs |
|---|---|---|---|
| 1. Counting | `t1_count.sh`, `t_visit.py` | `1-count.jsonl` | 5 per tool, Matomo also 5 without cookies, Umami 4 + 5 extra |
| 2. Script size and cookies | `t2_script.sh` | `2-script.jsonl` | 5 |
| 3. Memory and disk at rest | `t3_5_load.sh` | `3-memory.jsonl` | 5 |
| 4. Server with 2 GB and 1 GB, no swap | `t4_small.sh`, `small_boot.sh` | `4-small.jsonl` | 3 per size |
| 5. Load at 10, 50, 100 and 500 views per second | `t3_5_load.sh`, `t5_low.sh` | `5-load.jsonl` | 5 |
| 6. Dashboard speed with 1,000 and 1 million views | `t6_dash.sh` | `6-dash.jsonl`, `6-archive.jsonl` | 5 |
| 7. Crash at 50 views per second | `t7_crash.sh` | `7-crash.jsonl`, `7-crash-spread.jsonl` | 5, Plausible 10 |
| 8. Backup and restore with 1 million views | `t8_backup.sh` | `8-backup.jsonl` | 5 |
| 9. Update to the current version | `t9_*.sh`, `t_upd.py` | `9-upgrade.jsonl` | 2 |
| 10. Ad blocker | `t10_adblock.sh`, `t_ff.py` | `10-adblock.jsonl` | 3 |

The article shows medians. `make-charts.py` draws the charts from these files. The scripts expect this folder's contents in `~/b` on a test server; Python helpers starting with `t_` go in `~/b/t` without that prefix. They delete and restore data, so never run them on a server with real data.

## What went wrong, and what to know

1. **Load at 10 per second:** our own program reused connections that the server had just closed. All 15 runs were invalid and were repeated. `5-load.jsonl` has the valid runs, `5-load-original.jsonl` the first ones.
2. **Counting, Umami run 1:** stopped halfway because a request got no answer within 20 seconds, while a large download was running on the server. Cause not certain. See `1-count-aborted.jsonl`. Five extra runs were exact.
3. **Crashes:** in the first five Plausible runs, the crash always came shortly after it had saved its data. We added five runs with other moments, and the loss was larger.
4. **Automated browser:** Plausible ignores automated browsers. Our test browser hid that it was one.
5. **1 million views:** Plausible does not accept visits with a date in the past. We sent them normally and changed the dates in its database afterwards. That temporarily left 2.4 GB on disk. After ClickHouse had cleaned up, 100 MB was left, and tests 6 and 8 used that (`sizes.log`).
6. **Matomo has 996,670 of the 1 million views.** It leaves out addresses of Google and Microsoft crawlers, and 1,110 of our made-up visitors had such an address. We confirmed this with single visits (`matomo-ip.log`).
7. **Made-up visitors look alike.** That makes the data easier to compress than real data.
8. **Script size:** Plausible's script was sent without compression, those of Umami and Matomo with gzip. `2-script.jsonl` has both sizes.
9. **Update:** the first Matomo attempt was invalid, because installing the old version had stopped halfway. It was repeated.
10. **Test time:** about six hours for the three tools together, from `times.log` and the service log, including resets between runs. `tryouts/` contains trial runs, not results.
