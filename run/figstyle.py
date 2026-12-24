"""House style for the preview figures: flat, labelled, source-noted."""
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.ticker import FuncFormatter

INK = "#1f2933"
MUTED = "#6b7280"
GRID = "#e5e7eb"
BLUE = "#1f4e79"
TEAL = "#2a9d8f"
AMBER = "#e9a13b"
RED = "#c0392b"
PALETTE = [BLUE, TEAL, AMBER, RED, "#7d6b91", "#94a3b8"]

plt.rcParams.update({
    "figure.dpi": 110,
    "savefig.dpi": 160,
    "font.family": "DejaVu Sans",
    "font.size": 10,
    "axes.edgecolor": GRID,
    "axes.labelcolor": INK,
    "axes.titlesize": 13,
    "axes.titleweight": "bold",
    "axes.titlecolor": INK,
    "axes.spines.top": False,
    "axes.spines.right": False,
    "axes.grid": True,
    "grid.color": GRID,
    "grid.linewidth": 0.8,
    "xtick.color": MUTED,
    "ytick.color": MUTED,
    "legend.frameon": False,
    "legend.fontsize": 9,
    "figure.facecolor": "white",
})


def header(fig, title, subtitle, source, top=0.80, bottom=0.19, left=0.075, right=0.925):
    """Title block, subtitle and source line, with the axes area reserved so
    nothing overlaps the plot. Call after building the axes."""
    fig.subplots_adjust(top=top, bottom=bottom, left=left, right=right)
    fig.text(0.012, 0.985, title, fontsize=15, fontweight="bold", color=INK, va="top")
    fig.text(0.012, 0.935, subtitle, fontsize=10, color=MUTED, va="top")
    fig.text(0.012, 0.012, source, fontsize=7.2, color=MUTED, va="bottom")


def pct(x, _=None):
    return f"{x:.0f}%"


def pct1(x, _=None):
    return f"{x:.1f}%"


def save(fig, path):
    fig.savefig(path, bbox_inches="tight", pad_inches=0.25, facecolor="white")
    plt.close(fig)
    print("wrote", path)
