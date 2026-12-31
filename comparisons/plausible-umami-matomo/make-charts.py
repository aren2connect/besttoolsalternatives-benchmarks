#!/usr/bin/env python3
"""Draw the charts in images/ from the raw results. Usage: python3 make-charts.py [path to Chrome, Chromium or Edge]"""
import json, pathlib, statistics, subprocess, sys, tempfile
from html import escape

HERE = pathlib.Path(__file__).resolve().parent
BROWSER = sys.argv[1] if len(sys.argv) > 1 else "google-chrome"
INK, MUTED, AXIS = "#191919", "#666666", "#c2c2c2"
TOOLS = {"plausible": ("Plausible", "#257de0"), "umami": ("Umami", "#f47230"), "matomo": ("Matomo", "#00b894")}
SETUP = "Plausible CE 3.2.2, Umami 3.5.1, Matomo 6.0.1. Ubuntu VM, 4 cores, 8 GB RAM. 30 and 31 December 2026."
SITE = "besttoolsalternatives.com"


def rows(name):
    return [json.loads(line) for line in open(HERE / "results" / f"{name}.jsonl", encoding="utf-8")]


def text(x, y, s, size=18, fill=INK, anchor="start", weight=400):
    return f'<text x="{x:.1f}" y="{y:.1f}" font-size="{size}" fill="{fill}" text-anchor="{anchor}" font-weight="{weight}">{escape(s)}</text>'


def bar(x, y, w, h, color):
    r = min(4, w)
    return f'<path d="M{x} {y}h{w-r:.1f}a{r} {r} 0 0 1 {r} {r}v{h-2*r}a{r} {r} 0 0 1 -{r} {r}h-{w-r:.1f}z" fill="{color}"/>'


def chart(name, title, sub, note, groups, show):
    """groups: [(label, {tool: [values per run]})]; all groups share one scale."""
    med = statistics.median
    h, step = 470, 1144 / len(groups)
    top = max(med(v) for _, g in groups for v in g.values())
    o = [text(48, 58, title, 30, weight=600), text(48, 92, sub, 19, MUTED)]
    for k, (label, g) in enumerate(groups):
        x0 = 48 + k * step
        o.append(text(x0, 142, label, 18, weight=600))
        for i, (tool, v) in enumerate(g.items()):
            y, w = 190 + i * 70, (step - 190) * med(v) / top
            o += [text(x0 + 8, y - 9, TOOLS[tool][0], 17), bar(x0, y, w, 24, TOOLS[tool][1]), text(x0 + w + 12, y + 18, show(med(v)), 18, weight=600)]
        o.append(f'<line x1="{x0}" x2="{x0}" y1="164" y2="364" stroke="{AXIS}"/>')
    o += [text(48, h - 58, note, 16, MUTED), text(48, h - 32, SETUP, 16, MUTED), text(1152, h - 32, SITE, 16, MUTED, "end")]
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="{h}" font-family="system-ui,\'Segoe UI\',sans-serif"><rect width="1200" height="{h}" fill="#fff"/>{"".join(o)}</svg>'
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
        page = pathlib.Path(tmp) / "p.html"
        page.write_text(f'<!doctype html><meta charset="utf-8"><style>body{{margin:0}}svg{{display:block}}</style>{svg}', encoding="utf-8")
        out = HERE / "images" / f"{name}.png"
        out.unlink(missing_ok=True)
        subprocess.run([BROWSER, "--headless", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=2", f"--user-data-dir={tmp}/profile",
                        f"--window-size=1200,{h}", f"--screenshot={out}", page.as_uri()], check=True, capture_output=True, timeout=60)
        print(name, [(label, {t: med(v) for t, v in g.items()}) for label, g in groups])


dash, load = rows("6-dash"), rows("5-load")
opening = lambda data, period: {t: [r["dash"]["seconds"][0] for r in dash if (r["tool"], r["dataset"], r["period"]) == (t, data, period)] for t in TOOLS}
at = lambda rate, f: {t: [f(r) for r in load if r["load"]["tool"] == t and r["load"]["rate"] == rate] for t in TOOLS}
idle = {t: [r["idle_mb"] for r in rows("3-memory") if r["tool"] == t] for t in TOOLS}
for g in (opening("small", "today"), opening("big", "30d"), at(500, lambda r: r["stored"]), idle):
    assert all(len(v) == 5 for v in g.values())

chart("dashboard", "With 1 million views, Umami's dashboard took over 4 seconds", "Seconds until the dashboard was complete, first opening after a restart. Lower is better.",
      "Median of five runs. The dashboards do not show the same amount of information.",
      [("1,000 views, today", opening("small", "today")), ("1 million views, last 30 days", opening("big", "30d"))], lambda v: f"{v:.1f} s")
chart("busy", "At 500 views per second, only Plausible kept up", "Views stored out of 15,000 that were offered in 30 seconds. Higher is better.",
      "Median of five runs. At 10, 50 and 100 views per second, all three stored everything.", [("Stored views", at(500, lambda r: r["stored"]))], lambda v: f"{v:,.0f}")
chart("memory", "At rest, Plausible needed the most memory", "Memory in use in MB, database included. Lower is better.", "Median of five runs. Busy: highest value during 30 seconds at 500 views per second.",
      [("At rest", idle), ("Busy", at(500, lambda r: r["peak_mb"]))], lambda v: f"{v:,.0f} MB")
