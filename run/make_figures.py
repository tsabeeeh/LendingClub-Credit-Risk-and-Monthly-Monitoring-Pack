#!/usr/bin/env python3
"""Render the preview figures from out/*.csv (produced by the shipped SQL)."""
import os
import pandas as pd
import matplotlib.pyplot as plt
import figstyle as fs

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "out")
IMG = os.path.join(ROOT, "images")
SRC = "Source: LendingClub accepted loans, public extract 2007-2018Q4, 30% deterministic sample (501,586 loans, 2013-2017 vintages)."


def rd(n):
    return pd.read_csv(os.path.join(OUT, n + ".csv"))


def fig1():
    df = rd("01_vintage_curves")
    fig, ax = plt.subplots(figsize=(9.6, 4.8))
    for i, (y, g) in enumerate(df.groupby("VintageYear")):
        g = g.sort_values("MonthsOnBook")
        ax.plot(g.MonthsOnBook, g.cum_default_rate_pct, lw=2.2, color=fs.PALETTE[i % 6],
                label=str(int(y)))
        ax.scatter(g.MonthsOnBook.max(), g.cum_default_rate_pct.iloc[-1], s=22, color=fs.PALETTE[i % 6])
        ax.text(g.MonthsOnBook.max() + 0.3, g.cum_default_rate_pct.iloc[-1],
                "%.1f%%" % g.cum_default_rate_pct.iloc[-1], fontsize=8.5, color=fs.PALETTE[i % 6], va="center")
    ax.set_xlabel("Months on book")
    ax.set_ylabel("Cumulative default rate (%)")
    ax.set_xlim(0, 26)
    ax.legend(title="Origination year", ncol=5, loc="upper left", fontsize=8.5)
    fs.header(fig, "Vintage curves: cumulative default rate by months on book",
              "A vintage enters the curve only once it is old enough to be observed at that month on book.",
              SRC)
    fs.save(fig, os.path.join(IMG, "fig1_vintage_curves.png"))


def fig2():
    df = rd("03_grade_pd_lgd")
    fig, ax = plt.subplots(figsize=(9.6, 4.6))
    ax.bar(df.Grade, df.pd_24m_pct, color=fs.BLUE, width=0.6, label="Default rate at 24 months")
    for i, v in enumerate(df.pd_24m_pct):
        ax.text(i, v + 0.6, "%.1f%%" % v, ha="center", fontsize=9, color=fs.INK)
    ax.set_ylabel("Default rate at 24 months (%)")
    ax.set_ylim(0, df.pd_24m_pct.max() * 1.35)
    ax2 = ax.twinx()
    ax2.plot(df.Grade, df.lgd_pct, color=fs.AMBER, lw=2.4, marker="o", label="Loss given default")
    ax2.set_ylabel("Loss given default (%)", color=fs.AMBER)
    ax2.set_ylim(0, 100)
    ax2.grid(False)
    for i, v in enumerate(df.lgd_pct):
        ax2.text(i, v + 3, "%.0f%%" % v, ha="center", fontsize=8.5, color=fs.AMBER)
    ax.legend(loc="upper left", fontsize=8.5)
    fs.header(fig, "Risk rises steeply with grade, and so does loss severity",
              "Grades A to G, 501,586 loans. Default measured at 24 months on book; LGD = 1 - recoveries / funded.",
              SRC)
    fs.save(fig, os.path.join(IMG, "fig2_grade_pd_lgd.png"))


def fig3():
    df = rd("04_grade_dti_matrix").set_index("Grade")
    cols = ["dti_under_10", "dti_10_20", "dti_20_30", "dti_30_40", "dti_40_plus"]
    labels = ["<10", "10-20", "20-30", "30-40", "40+"]
    fig, ax = plt.subplots(figsize=(9.6, 4.6))
    im = ax.imshow(df[cols].values, cmap="Blues", aspect="auto")
    ax.set_xticks(range(len(labels))); ax.set_xticklabels(labels)
    ax.set_yticks(range(len(df))); ax.set_yticklabels(df.index)
    ax.set_xlabel("Debt-to-income band (%)"); ax.set_ylabel("Grade")
    for i in range(len(df)):
        for j, c in enumerate(cols):
            v = df[c].values[i]
            ax.text(j, i, "%.1f" % v, ha="center", va="center", fontsize=9,
                    color="white" if v > df[cols].values.max() * 0.6 else fs.INK)
    ax.grid(False)
    fig.colorbar(im, ax=ax, shrink=0.8, label="Default rate at 24 months (%)")
    fs.header(fig, "Default rate at 24 months by grade and debt-to-income band",
              "Within every grade, the DTI band separates risk; the effect is largest in the lower grades.",
              SRC, top=0.78)
    fs.save(fig, os.path.join(IMG, "fig3_grade_dti_matrix.png"))


def fig4():
    df = rd("05_expected_loss")
    fig, ax = plt.subplots(figsize=(9.6, 4.4))
    ax.bar(df.Grade, df.el_rate_pct, color=fs.RED, width=0.6)
    for i, (v, e) in enumerate(zip(df.el_rate_pct, df.expected_loss)):
        ax.text(i, v + 0.5, "%.1f%%\n$%.1fm" % (v, e / 1e6), ha="center", fontsize=8.5, color=fs.INK)
    ax.set_ylabel("Expected loss as % of exposure")
    ax.set_ylim(0, df.el_rate_pct.max() * 1.45)
    ax.set_xlabel("Grade")
    fs.header(fig, "Expected loss by grade: PD x LGD x exposure",
              "Rules-based expected loss on loans observed 24 months or more; not a pricing model.",
              SRC)
    fs.save(fig, os.path.join(IMG, "fig4_expected_loss.png"))


def fig5():
    df = rd("02_delinquency_funnel").sort_values("vintage_year")
    fig, ax = plt.subplots(figsize=(9.6, 4.4))
    x = range(len(df))
    ax.bar(x, df.default_rate_pct, color=fs.RED, width=0.55, label="Defaulted")
    ax.bar(x, df.delinquent_rate_pct, bottom=df.default_rate_pct, color=fs.AMBER, width=0.55, label="Open and delinquent")
    for i, (d, dl) in enumerate(zip(df.default_rate_pct, df.delinquent_rate_pct)):
        ax.text(i, d + dl + 0.4, "%.1f%%" % (d + dl), ha="center", fontsize=9, color=fs.INK)
    ax.set_xticks(list(x)); ax.set_xticklabels([str(int(y)) for y in df.vintage_year])
    ax.set_ylabel("Share of loans (%)")
    ax.set_xlabel("Origination year")
    ax.legend(loc="upper right", fontsize=8.5)
    fs.header(fig, "Snapshot condition of each vintage, loans 12+ months on book",
              "Younger vintages carry more open and delinquent balance simply because less time has passed.",
              SRC)
    fs.save(fig, os.path.join(IMG, "fig5_delinquency_funnel.png"))


def fig6():
    df = rd("06_early_warning")
    df = df[df.flag != "NO HISTORY"].copy()
    df["q"] = df.vintage_quarter.astype(str)
    fig, ax = plt.subplots(figsize=(11.0, 4.6))
    colours = [fs.RED if f == "FLAG" else fs.BLUE for f in df.flag]
    ax.bar(range(len(df)), df.default_rate_12m_pct, color=colours, width=0.75)
    ax.plot(range(len(df)), df.prior4_avg_pct, color=fs.MUTED, lw=1.4, label="Trailing 4-quarter average")
    ax.set_xticks(range(0, len(df), 2))
    ax.set_xticklabels(df.q.iloc[::2], rotation=45, ha="right", fontsize=7.5)
    ax.set_ylabel("Default rate at 12 months (%)")
    ax.legend(loc="upper left", fontsize=8.5)
    fs.header(fig, "Early warning: 12-month default rate by origination quarter",
              "Red bars are more than 25% above the trailing four-quarter average: the monthly pack flags these.",
              SRC)
    fs.save(fig, os.path.join(IMG, "fig6_early_warning.png"))


if __name__ == "__main__":
    os.makedirs(IMG, exist_ok=True)
    fig1(); fig2(); fig3(); fig4(); fig5(); fig6()
