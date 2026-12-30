#!/usr/bin/env python3
"""Draw the charts in images/ from the raw results of the final run.

Usage: python3 make-charts.py [path to Chrome, Chromium or Edge]
Needs only the Python standard library and a Chromium-based browser.
"""
import collections, json, pathlib, statistics, subprocess, sys, tempfile
from html import escape

HERE = pathlib.Path(__file__).resolve().parent
RUN = "2026-12-29-1737-full"
BROWSER = sys.argv[1] if len(sys.argv) > 1 else "google-chrome"

INK, MUTED, GRID, AXIS = "#191919", "#666666", "#e7e7e7", "#c2c2c2"
COLOR = {"sqlite": "#257de0", "sqlite-queue": "#257de0", "postgres": "#f47230", "mysql": "#00b894"}
NAME = {"sqlite": "SQLite", "sqlite-queue": "SQLite with writer queue", "postgres": "PostgreSQL", "mysql": "MySQL"}
MAIN = ["sqlite", "postgres", "mysql"]
CLIENTS = [1, 4, 16, 64]
SETUP = "SQLite 3.46.1, PostgreSQL 18.7, MySQL 8.4.13. Ubuntu 26.04 VM, 4 cores, 8 GB RAM, SATA SSD mirror. 29 December 2026."
SITE = "besttoolsalternatives.com"

tps, p99, errors = collections.defaultdict(list), collections.defaultdict(list), collections.Counter()
for line in open(HERE / "results" / RUN / "runs.jsonl", encoding="utf-8"):
    r = json.loads(line)
    if r["mode"] != "run":
        continue
    key = (r["write_pct"], r["clients"], r["db"])
    tps[key].append(r["tps"])
    errors[r["db"]] += r["errors"]
    if r["write_ms"]:
        p99[key].append(r["write_ms"]["p99"])
assert all(len(v) == 5 for v in tps.values()) and len(tps) == 48
med = statistics.median
whole = lambda v: f"{int(v + 0.5):,}"  # same rounding as summary.txt


def text(x, y, s, size=18, fill=INK, anchor="start", weight=400):
    return f'<text x="{x:.1f}" y="{y:.1f}" font-size="{size}" fill="{fill}" text-anchor="{anchor}" font-weight="{weight}">{escape(s)}</text>'


def hline(x1, x2, y, color):
    return f'<line x1="{x1}" x2="{x2}" y1="{y:.1f}" y2="{y:.1f}" stroke="{color}"/>'


def bar(x, y, w, h, color):
    r = min(4, w)
    return f'<path d="M{x} {y}h{w-r:.1f}a{r} {r} 0 0 1 {r} {r}v{h-2*r}a{r} {r} 0 0 1 -{r} {r}h-{w-r:.1f}z" fill="{color}"/>'


def legend(x, y, dbs):
    out = []
    for db in dbs:
        out += [f'<circle cx="{x+6}" cy="{y-6}" r="6" fill="{COLOR[db]}"/>', text(x + 20, y, NAME[db], 18, MUTED)]
        x += 50 + len(NAME[db]) * 10
    return out


def footer(h, note, setup=None):
    return [text(48, h - 58, note, 16, MUTED), text(48, h - 32, setup or SETUP, 16, MUTED), text(1152, h - 32, SITE, 16, MUTED, "end")]


def lines(name, pct, top, step, title, sub):
    H, L, R, T, B = 720, 120, 940, 180, 560
    y = lambda v: B - (B - T) * v / top
    x = lambda i: L + 40 + i * (R - L - 40) / 3
    o = [text(48, 58, title, 30, weight=600), text(48, 92, sub, 19, MUTED)] + legend(48, 136, MAIN)
    for v in range(0, top + 1, step):
        o += [hline(L, R, y(v), GRID if v else AXIS), text(L - 12, y(v) + 6, f"{v:,}", 17, MUTED, "end")]
    for i, c in enumerate(CLIENTS):
        o.append(text(x(i), B + 28, str(c), 17, MUTED, "middle"))
    o.append(text((L + R) / 2, B + 58, "Clients working at the same time", 17, MUTED, "middle"))
    for db in MAIN:
        vals = [tps[(pct, c, db)] for c in CLIENTS]
        for i, v in enumerate(vals):
            o.append(f'<line x1="{x(i):.1f}" x2="{x(i):.1f}" y1="{y(min(v)):.1f}" y2="{y(max(v)):.1f}" stroke="{COLOR[db]}" stroke-width="2" opacity=".55"/>')
        pts = " ".join(f"{x(i):.1f},{y(med(v)):.1f}" for i, v in enumerate(vals))
        o.append(f'<polyline points="{pts}" fill="none" stroke="{COLOR[db]}" stroke-width="2.5" stroke-linejoin="round" stroke-linecap="round"/>')
        for i, v in enumerate(vals):
            o.append(f'<circle cx="{x(i):.1f}" cy="{y(med(v)):.1f}" r="5" fill="{COLOR[db]}" stroke="#fff" stroke-width="2"/>')
        o.append(text(R + 18, y(med(vals[-1])) + 6, f"{NAME[db]} {whole(med(vals[-1]))}", 18, weight=600))
    save(name, H, o + footer(H, "Dots: median of five runs. Thin vertical lines: lowest and highest run, where visible. SQLite with a writer queue has its own chart."))


def latency():
    H, L, W = 520, 300, 720
    dbs = ["postgres", "mysql", "sqlite-queue", "sqlite"]
    top = max(med(p99[(10, 16, d)]) for d in dbs)
    o = [text(48, 58, "With 16 clients, SQLite's slowest writes took seconds", 30, weight=600),
         text(48, 92, "99% of the writes in a run finished within this time. 16 clients, 10% writes. Lower is better.", 19, MUTED)]
    for i, d in enumerate(dbs):
        v, yy = med(p99[(10, 16, d)]), 146 + i * 66
        w = W * v / top
        o += [text(L - 16, yy + 18, NAME[d], 18, anchor="end"), bar(L, yy, w, 24, COLOR[d]), text(L + w + 12, yy + 18, f"{whole(v)} ms", 18, weight=600)]
    o.append(f'<line x1="{L}" x2="{L}" y1="130" y2="384" stroke="{AXIS}"/>')
    save("response-times", H, o + footer(H, "Median of the five per-run values (p99). Writer queue: the app lets writes take turns before they reach SQLite."))


def writer_queue():
    H, dbs = 440, ["sqlite", "sqlite-queue"]
    o = [text(48, 58, "Letting writers take turns made SQLite faster and steadier", 30, weight=600),
         text(48, 92, "SQLite under heavy load: 64 clients, 10% writes. Each panel has its own scale.", 19, MUTED)]
    for k, (label, data, unit) in enumerate((("Completed actions per second. Higher is better.", tps, ""),
                                             ("99% of the writes in a run finished within. Lower is better.", p99, " ms"))):
        x0 = 48 + k * 580
        o.append(text(x0, 146, label, 18, MUTED))
        top = max(med(data[(10, 64, d)]) for d in dbs)
        for i, d in enumerate(dbs):
            v, yy = med(data[(10, 64, d)]), 194 + i * 74
            w = 380 * v / top
            o += [text(x0 + 8, yy - 9, NAME[d], 17), bar(x0, yy, w, 24, COLOR[d]), text(x0 + w + 12, yy + 18, whole(v) + unit, 18, weight=600)]
        o.append(f'<line x1="{x0}" x2="{x0}" y1="168" y2="300" stroke="{AXIS}"/>')
    save("writer-queue", H, o + footer(H, "Median of five runs. Writer queue: the app lets writes take turns before they reach SQLite."))


def overview():
    H = 1100
    o = [text(48, 60, "SQLite reads fastest, PostgreSQL wins when many clients write", 32, weight=600),
         text(48, 96, "Completed actions per second. Higher is better. Each panel has its own scale.", 19, MUTED)] + legend(48, 140, MAIN)
    cols = [(0, "Read only"), (10, "10% writes"), (100, "Only writes")]
    for row, c in enumerate((1, 4, 64)):
        y0 = 196 + row * 250
        o += [text(48, y0, "1 client" if c == 1 else f"{c} clients at the same time", 22, weight=600), hline(48, 1152, y0 + 14, GRID)]
        for k, (pct, label) in enumerate(cols):
            x0 = 48 + k * 380
            o.append(text(x0, y0 + 48, label, 18, MUTED))
            top = max(med(tps[(pct, c, d)]) for d in MAIN)
            for i, d in enumerate(MAIN):
                v, yy = med(tps[(pct, c, d)]), y0 + 66 + i * 46
                w = 245 * v / top
                o += [bar(x0, yy, w, 24, COLOR[d]), text(x0 + w + 10, yy + 18, whole(v), 18, weight=600)]
            o.append(f'<line x1="{x0}" x2="{x0}" y1="{y0+58}" y2="{y0+190}" stroke="{AXIS}"/>')
    n = errors["sqlite"]
    assert errors["sqlite-queue"] == errors["postgres"] == errors["mysql"] == 0
    o += [text(48, 956, f'"Database is locked" errors: {n} with SQLite, 0 when the app let writers take turns.', 20, weight=600),
          text(48, 984, "PostgreSQL and MySQL had no errors. Count covers all runs of the test.", 18, MUTED)]
    save("overview", H, o + footer(H, "Median of five runs. Treat small differences as a tie. Clients never pause, so 64 clients is far heavier than 64 visitors."))


def save(name, h, parts):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="{h}" font-family="system-ui,\'Segoe UI\',sans-serif"><rect width="1200" height="{h}" fill="#fff"/>{"".join(parts)}</svg>'
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
        page = pathlib.Path(tmp) / "p.html"
        page.write_text(f'<!doctype html><meta charset="utf-8"><style>body{{margin:0}}svg{{display:block}}</style>{svg}', encoding="utf-8")
        out = HERE / "images" / f"{name}.png"
        out.parent.mkdir(exist_ok=True)
        out.unlink(missing_ok=True)
        subprocess.run([BROWSER, "--headless", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=2",
                        f"--user-data-dir={tmp}/profile", f"--window-size=1200,{h}", f"--screenshot={out}", page.as_uri()],
                       check=True, capture_output=True, timeout=60)
        assert out.exists()
        print(out.name, out.stat().st_size)


EXTRA = HERE / "results" / "2026-12-29-extra"
SETUP_EXTRA = SETUP.replace("29 December 2026", "29 and 30 December 2026")


def extra(name):
    return [json.loads(line) for line in open(EXTRA / f"{name}.jsonl", encoding="utf-8")]


def panels(name, title, sub, note, groups):
    """groups: [(label, [(name, value, shown value, color)])], next to each other, each with its own scale."""
    n = len(groups)
    rows = max(len(g[1]) for g in groups)
    H, step = 260 + rows * 74, (1104 + 40) / n
    o = [text(48, 58, title, 30, weight=600), text(48, 92, sub, 19, MUTED)]
    for k, (label, items) in enumerate(groups):
        x0 = 48 + k * step
        o.append(text(x0, 142, label, 18, INK, weight=600))
        top = max(v for _, v, _, _ in items)
        for i, (nm, v, shown, color) in enumerate(items):
            yy, w = 190 + i * 74, (step - 170) * v / top
            o += [text(x0 + 8, yy - 9, nm, 17), text(x0 + w + 12, yy + 18, shown, 18, weight=600)]
            if v:
                o.append(bar(x0, yy, w, 24, color))
        o.append(f'<line x1="{x0}" x2="{x0}" y1="164" y2="{164 + rows * 74 - 16}" stroke="{AXIS}"/>')
    save(name, H, o + footer(H, note, SETUP_EXTRA))


def backup_missing():
    rows = [r for r in extra("backup") if r["method"] == "sqlite-cp"]
    others = [r for r in extra("backup") if r["method"] != "sqlite-cp"]
    miss = lambda r: max(0, r["comments_before"] - r["restored"]["comments"])
    assert len(rows) == 10 and len(others) == 40 and not any(map(miss, others))
    assert all(r["exit"] == 0 and r["integrity"] == "ok" for r in rows)
    H, L, B, T = 640, 90, 500, 180
    top = max(map(miss, rows))
    o = [text(48, 58, "Copying a live SQLite file lost confirmed comments every time", 30, weight=600),
         text(48, 92, "Confirmed comments missing from each copy made with cp. No error, and SQLite's integrity check said ok.", 19, MUTED),
         text(48, 136, "The 40 backups with .backup, VACUUM INTO, pg_dump and mysqldump missed none.", 19, weight=600), hline(48, 1152, B, AXIS)]
    x = L
    for load, label in (("calm", "Calm: 200 actions per second"), ("full", "Full speed")):
        start = x
        for r in (r for r in rows if r["load"] == load):
            h = (B - T - 20) * miss(r) / top
            o += [f'<path d="M{x} {B}v-{h-4:.1f}a4 4 0 0 1 4 -4h52a4 4 0 0 1 4 4v{h-4:.1f}z" fill="{COLOR["sqlite"]}"/>',
                  text(x + 30, B - h - 10, str(miss(r)), 18, anchor="middle", weight=600)]
            x += 96
        o.append(text((start + x - 36) / 2, B + 32, label, 18, MUTED, "middle"))
        x += 60
    save("backup-missing", H, o + footer(H, "Each bar is one copy, made while four clients kept using the database.", SETUP_EXTRA))


def reports():
    t = collections.defaultdict(list)
    for r in extra("report"):
        if r["mode"] == "report":
            t[(r["query"], r["db"])].append(r["median_ms"])
    g = [(label, [(NAME[d], med(t[(q, d)]), f"{whole(med(t[(q, d)]))} ms", COLOR[d]) for d in MAIN])
         for q, label in (("report: comments per day", "Comments per day"), ("report: top 10 authors", "Top 10 authors"))]
    panels("reports", "PostgreSQL was fastest at both reports", "Time per report over 500,000 comments. Lower is better. Each panel has its own scale.",
           "Median of five rounds.", g)


def memory():
    m = collections.defaultdict(list)
    for r in extra("memory"):
        m[(r["db"], r["connections"])].append(r["mb"])
    assert all(len(v) == 5 for v in m.values()) and len(m) == 6
    panels("memory", "SQLite used far less memory", "Memory in use with 64 open connections, right after starting. Lower is better.",
           "Median of five rounds. SQLite is the whole test program including the database. PostgreSQL and MySQL may use a 2 GB cache.",
           [("", [(NAME[d], med(m[(d, 64)]), f"{whole(med(m[(d, 64)]))} MB", COLOR[d]) for d in MAIN])])


def large():
    t = collections.defaultdict(list)
    for r in [r for r in extra("large") if r["db"] != "mysql"] + extra("large-mysql"):  # MySQL: the repeat with 5 GB
        if r["mode"] == "run" and r["write_pct"] == 10:
            t[(r["clients"], r["db"])].append(r["tps"])
    assert all(len(v) == 5 for v in t.values())
    panels("large-database", "On a database larger than memory, SQLite led with few clients",
           "8 to 10 GB of data, 8 GB of memory, 10% writes. Completed actions per second. Higher is better. Own scale per panel.",
           "Median of five repeats, tested once. PostgreSQL and MySQL are equal with 64 clients. SQLite without a writer queue.",
           [("1 client" if c == 1 else f"{c} clients", [(NAME[d], med(t[(c, d)]), whole(med(t[(c, d)])), COLOR[d]) for d in MAIN]) for c in (1, 4, 64)])


overview()
lines("read-only", 0, 60000, 10000, "SQLite handled the most reads at every load", "Pages read per second, no writes. Higher is better.")
lines("mixed-10-percent-writes", 10, 16000, 4000, "With 10% writes, PostgreSQL pulls ahead from 4 clients", "Completed actions per second, 90% reads and 10% writes. Higher is better.")
lines("only-writes", 100, 7000, 1000, "PostgreSQL and MySQL write faster with more clients, SQLite does not", "Comments saved per second, no reads. Higher is better.")
latency()
writer_queue()
backup_missing()
reports()
memory()
large()
