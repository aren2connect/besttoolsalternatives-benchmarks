# Best Tools Alternatives: benchmarks

Scripts, settings and raw results behind the hands-on comparisons on [besttoolsalternatives.com](https://besttoolsalternatives.com).

| Comparison | Version |
|---|---|
| [SQLite vs PostgreSQL vs MySQL](comparisons/sqlite-postgresql-mysql/) | 1.1, 30 December 2026 |
| [Plausible vs Umami vs Matomo](comparisons/plausible-umami-matomo/) | 1.2, 31 December 2026 |
| [Docker vs Podman vs nerdctl](comparisons/docker-podman-nerdctl/) | 1.3, 1 January 2027 |

## Who did what

*We* means Aren Breur, who led the project, and an AI assistant.

- **Aren** started the project, decided what to compare and for whom, provided the test server, personally did the hands-on part (installing, using and restoring), made the decisions along the way, and draws the conclusions.
- **The AI assistant** worked out the test plan, wrote the benchmark scripts, ran them on Aren's instructions and helped analyse the results.

## How to read the numbers

- We publish the median and the lowest and highest value of all repeats. If ranges overlap, or an earlier full run does not confirm a difference, we do not name a winner.
- Everything ran on one virtual machine on one home server that also runs other services. Compare the tools with each other; do not expect the same absolute numbers on your hardware.
- We keep the runs that went wrong and explain why in the changelog.

## License

[MIT](LICENSE)
