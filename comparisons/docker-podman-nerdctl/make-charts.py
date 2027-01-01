#!/usr/bin/env python3
"""Draw the charts in images/ from the raw results. Usage: python3 make-charts.py [path to Chrome, Chromium or Edge]"""
import json, pathlib, statistics, subprocess, sys, tempfile, textwrap
from html import escape

HERE = pathlib.Path(__file__).resolve().parent
BROWSER = sys.argv[1] if len(sys.argv) > 1 else "google-chrome"
INK, MUTED, AXIS = "#191919", "#666666", "#c2c2c2"
TOOLS = {"docker": ("Docker", "#257de0"), "podman": ("Podman", "#f47230"), "nerdctl": ("nerdctl", "#00b894")}
SETUP = "Docker 29.10.2, Podman 5.7.0, nerdctl 2.4.5. Ubuntu 26.04 VM, 4 cores, 8 GB RAM. 31 Dec 2026 – 1 Jan 2027."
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
    render(name, 1200, h, 2, o)
    # Narrow version for phones: the same bars, with the groups below each other.
    lines = lambda s_, n: textwrap.wrap(s_, n)
    o, y = [], 30
    for l in lines(title, 34): o.append(text(16, y, l, 20, weight=600)); y += 26
    for l in lines(sub, 48): o.append(text(16, y, l, 14, MUTED)); y += 20
    for label, g in groups:
        y += 24
        o.append(text(16, y, label, 16, weight=600)); y += 14; y0 = y
        for tool, v in g.items():
            w = 190 * med(v) / top
            o += [text(24, y + 18, TOOLS[tool][0], 15), bar(90, y + 2, w, 22, TOOLS[tool][1]), text(90 + w + 8, y + 19, show(med(v)), 15, weight=600)]; y += 32
        o.append(f'<line x1="90" x2="90" y1="{y0}" y2="{y - 6}" stroke="{AXIS}"/>')
    y += 20
    for l in lines(note, 54): o.append(text(16, y, l, 12.5, MUTED)); y += 18
    o.append(text(16, y, SITE, 12.5, MUTED))
    render(name + "-mobile", 375, y + 16, 3, o)
    print(name, [(label, {t: med(v) for t, v in g.items()}) for label, g in groups])


def render(name, width, h, scale, o):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{h}" font-family="system-ui,\'Segoe UI\',sans-serif"><rect width="{width}" height="{h}" fill="#fff"/>{"".join(o)}</svg>'
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
        page = pathlib.Path(tmp) / "p.html"
        page.write_text(f'<!doctype html><meta charset="utf-8"><style>body{{margin:0}}svg{{display:block}}</style>{svg}', encoding="utf-8")
        out = HERE / "images" / f"{name}.png"
        out.unlink(missing_ok=True)
        subprocess.run([BROWSER, "--headless", "--disable-gpu", "--hide-scrollbars", f"--force-device-scale-factor={scale}", f"--user-data-dir={tmp}/profile",
                        f"--window-size={width},{h}", f"--screenshot={out}", page.as_uri()], check=True, capture_output=True, timeout=60)


DEFAULT = {"docker": "docker-root", "podman": "podman-rootless", "nerdctl": "nerdctl-root"}


def pick(file, field, modes, **want):
    data = rows(file)
    g = {t: [r[field] for r in data if r["mode"] == m and field in r and all(r.get(k) == v for k, v in want.items())] for t, m in modes.items()}
    assert all(len(v) == 5 for v in g.values()), (file, want, {t: len(v) for t, v in g.items()})
    return g


ROOT = {t: f"{t}-root" for t in TOOLS}
ROOTLESS = {t: f"{t}-rootless" for t in TOOLS}
NORMAL = "Docker and nerdctl as root, Podman as a normal user: the way each one is normally installed."

starts = rows("3-start")
ONE = {t: [statistics.median(r["seconds"] for r in starts if (r["mode"], r["test"], r["round"]) == (m, "run", n)) for n in range(1, 6)] for t, m in DEFAULT.items()}

chart("memory", "At rest, Podman uses next to nothing", "Memory in MB used by the program itself, without the containers' own memory. Lower is better.", "Median of five runs. " + NORMAL,
      [("No containers", pick("2-memory", "mb", DEFAULT, containers=0)), ("30 in one shared network", pick("2b-memory-network", "mb", DEFAULT)),
       ("30, started separately", pick("2-memory", "mb", DEFAULT, containers=30, with_ports=None))], lambda v: f"{v:,.0f} MB")
chart("start", "nerdctl needs far longer to start 30 containers at once", "Seconds. Lower is better.", "Median of five runs. " + NORMAL,
      [("One container", ONE), ("30 at once", pick("3-start", "seconds", DEFAULT, test="30-at-once"))], lambda v: f"{v:.1f} s")
chart("web", "Without root, web traffic is much slower", "Requests per second to a small web page in a container. Higher is better.", "Median of five runs, 0 failed requests.",
      [("As root", pick("5-network", "web_requests_per_second", ROOT)), ("Without root", pick("5-network", "web_requests_per_second", ROOTLESS))], lambda v: f"{v:,.0f}")
