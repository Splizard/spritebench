#!/usr/bin/env python3
"""Turn benchmark runs into one results folder that can be committed.

  make_set.py <out-dir> <platform> <run-dir>[:lang,lang...] ...

Each run dir is a bench/results/<run-name>. A language's numbers come from the
first run that lists it (no list: every language in the run). Passes of a
language that an earlier run already supplied are kept as well, marked "check"
instead of "result": they tell whether two sessions are comparable. No pass is
ever left out.

Writes passes.csv (every pass), summary.csv (median and range) and chart.svg,
which is drawn from summary.csv and passes.csv as written."""

import csv
import os
import statistics
import sys

NAMES = {
    "cpp": "C++", "odin": "Odin", "graphicsgd": "Go", "cs": "C#",
    "rustdisengaged": "Rust (disengaged)", "rustbalanced": "Rust (balanced)",
    "swift": "Swift", "gds": "GDScript",
}


def collect(platform, specs):
    rows, taken = [], {}
    for spec in specs:
        run_dir, _, langs = spec.partition(":")
        run = os.path.basename(os.path.normpath(run_dir))
        langs = langs.split(",") if langs else list(NAMES)
        for lang, name in NAMES.items():
            path = os.path.join(run_dir, f"{lang}_{platform}_sprites.csv")
            if not os.path.exists(path):
                continue
            if lang in langs:
                taken.setdefault(lang, run)
            use = "result" if taken.get(lang) == run else "check"
            with open(path) as f:
                for n, line in enumerate((l for l in f if l.strip()), 1):
                    sprites, target, fps = line.split()
                    rows.append([platform, name, run, n, sprites, target, fps, use])
    return rows


def summarise(rows):
    out = []
    for key in dict.fromkeys((r[1], r[2], r[7]) for r in rows):
        v = [int(r[4]) for r in rows if (r[1], r[2], r[7]) == key]
        out.append([rows[0][0], key[0], int(statistics.median(v)), min(v), max(v), len(v), key[1], key[2]])
    return sorted(out, key=lambda r: (r[7] != "result", -r[2]))


def write(path, header, rows):
    with open(path, "w", newline="") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(header)
        w.writerows(rows)


def chart(out, platform):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    from matplotlib.ticker import FuncFormatter

    with open(os.path.join(out, "summary.csv")) as f:
        rows = [r for r in csv.DictReader(f) if r["use"] == "result"]
    with open(os.path.join(out, "passes.csv")) as f:
        passes = [r for r in csv.DictReader(f) if r["use"] == "result"]

    ink, soft, grid, blue = "#191919", "#666666", "#e4e4e4", "#257de0"
    plt.rcParams.update({"font.family": "sans-serif", "svg.fonttype": "none", "svg.hashsalt": "spritebench"})
    fig, ax = plt.subplots(figsize=(9, 0.52 * len(rows) + 1.7))
    fig.patch.set_facecolor("white")
    top = max(int(r["max"]) for r in rows)
    for y, r in enumerate(rows):
        med, lo, hi = int(r["median"]), int(r["min"]), int(r["max"])
        ax.barh(y, med, height=0.55, color=blue, zorder=2)
        ax.plot([lo, hi], [y, y], color=ink, lw=1.2, zorder=3)
        mine = [int(p["sprites"]) for p in passes if p["language"] == r["language"]]
        ax.scatter(mine, [y] * len(mine), s=26, color=ink, edgecolors="white", linewidths=1, zorder=4)
        ax.annotate(f"{med:,}", (hi, y), xytext=(8, 0), textcoords="offset points",
                    va="center", color=ink, fontsize=10, fontweight="bold")
    ax.set_yticks(range(len(rows)),
                  [r["language"] for r in rows], fontsize=10.5, color=ink)
    ax.invert_yaxis()
    ax.set_xlim(0, top * 1.12)
    ax.xaxis.set_major_formatter(FuncFormatter(lambda v, _: f"{v:,.0f}"))
    ax.tick_params(axis="x", colors=soft, labelsize=9, length=0)
    ax.tick_params(axis="y", length=0)
    ax.grid(axis="x", color=grid, lw=0.8, zorder=0)
    ax.set_axisbelow(True)
    for side in ("top", "right", "bottom"):
        ax.spines[side].set_visible(False)
    ax.spines["left"].set_color("#bbbbbb")
    counts = sorted({int(r["passes"]) for r in rows})
    n = "/".join(map(str, counts))
    fig.text(0.012, 0.975, f"Sprites held at 60 fps on {platform.capitalize()}", fontsize=14,
             fontweight="bold", color=ink, va="top")
    fig.text(0.012, 0.975 - 0.30 / fig.get_figheight(),
             f"More is better. Bar and number: median of {n} passes. Dots: each pass; line: lowest to highest.",
             fontsize=9.5, color=soft, va="top")
    fig.tight_layout(rect=(0, 0, 1, 1 - 0.55 / fig.get_figheight()))
    fig.savefig(os.path.join(out, "chart.svg"), metadata={"Date": None})
    return fig


def main():
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    out, platform, specs = sys.argv[1], sys.argv[2], sys.argv[3:]
    os.makedirs(out, exist_ok=True)
    rows = collect(platform, specs)
    write(os.path.join(out, "passes.csv"),
          ["platform", "language", "run", "pass", "sprites", "target_fps", "fps_at_max", "use"], rows)
    write(os.path.join(out, "summary.csv"),
          ["platform", "language", "median", "min", "max", "passes", "run", "use"], summarise(rows))
    chart(out, platform)


if __name__ == "__main__":
    main()
