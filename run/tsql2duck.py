"""Minimal, documented T-SQL -> DuckDB translation layer.

Purpose: let the *same* SQL text that ships as SQL Server / T-SQL run on DuckDB
so that every number in a README or chart is produced by the shipped queries,
without needing a SQL Server instance to reproduce the portfolio project.

Only the constructs listed in RULES are rewritten. Anything else in the SQL must
be written in the shared subset (standard CTEs, joins, window functions,
CASE/COALESCE, explicit CASTs). See docs/parity.md in the repo.
"""
import re

RULES = [
    "GO batch separators and USE <db> lines are dropped",
    "DATEDIFF(unit, start, end)  -> date_diff('unit', start, end)",
    "DATEADD(unit, n, base)      -> (base + (n) * INTERVAL 1 unit)",
    "DATETRUNC(unit, x)          -> date_trunc('unit', x)",
    "PERCENTILE_CONT(p) WITHIN GROUP (ORDER BY x) OVER (PARTITION BY g) -> quantile_cont(x, p) OVER (PARTITION BY g)",
    "ISNULL(a,b)                 -> COALESCE(a,b)",
    "LEN(x)                      -> LENGTH(x)",
    "STDEV(x)                    -> STDDEV(x)",
    "GETDATE()                   -> CURRENT_DATE",
    "NVARCHAR(n)/VARCHAR(n)/CHAR(n) -> VARCHAR",
    "[identifier] brackets are removed (no list literals are used in the subset)",
    "Integer division is never left implicit: queries cast to DECIMAL explicitly",
]


def _call_bounds(sql, start):
    i = sql.index("(", start)
    depth, j = 0, i
    while j < len(sql):
        ch = sql[j]
        if ch == "(":
            depth += 1
        elif ch == ")":
            depth -= 1
            if depth == 0:
                return i, j
        elif ch in "'\"":
            q = ch
            j += 1
            while j < len(sql) and sql[j] != q:
                j += 1
        j += 1
    raise ValueError("unbalanced parenthesis in: " + sql[start:start + 80])


def _split_args(body):
    parts, depth, cur, i = [], 0, "", 0
    in_str = None
    while i < len(body):
        ch = body[i]
        if in_str:
            cur += ch
            if ch == in_str:
                in_str = None
        elif ch in "'\"":
            in_str = ch
            cur += ch
        elif ch == "(":
            depth += 1
            cur += ch
        elif ch == ")":
            depth -= 1
            cur += ch
        elif ch == "," and depth == 0:
            parts.append(cur)
            cur = ""
        else:
            cur += ch
        i += 1
    parts.append(cur)
    return [p.strip() for p in parts]


def _render(fn, args):
    fn = fn.upper()
    if fn == "DATEDIFF":
        unit, a, b = args
        return "date_diff('%s', %s, %s)" % (unit.lower(), a, b)
    if fn == "DATEADD":
        unit, n, base = args
        return "(%s + (%s) * INTERVAL 1 %s)" % (base, n, unit.lower())
    if fn == "DATETRUNC":
        unit, x = args
        return "date_trunc('%s', %s)" % (unit.lower(), x)
    raise ValueError(fn)


def _rewrite_calls(sql, names):
    for fn in names:
        pat = re.compile(r"\b" + fn + r"\s*\(", re.I)
        pos, out = 0, []
        while True:
            m = pat.search(sql, pos)
            if not m:
                out.append(sql[pos:])
                break
            out.append(sql[pos:m.start()])
            a, b = _call_bounds(sql, m.start())
            out.append(_render(fn, _split_args(sql[a + 1:b])))
            pos = b + 1
        sql = "".join(out)
    return sql


def translate(sql):
    sql = re.sub(r"(?im)^[ \t]*GO[ \t]*;?[ \t]*$", "", sql)
    sql = re.sub(r"(?im)^[ \t]*USE[ \t]+\[?\w+\]?[ \t]*;?[ \t]*$", "", sql)
    sql = _rewrite_calls(sql, ["DATEDIFF", "DATEADD", "DATETRUNC"])
    # PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY x) OVER (PARTITION BY g)
    #   -> quantile_cont(x, 0.9) OVER (PARTITION BY g)
    sql = re.sub(
        r"PERCENTILE_CONT\s*\(\s*([\d.]+)\s*\)\s*WITHIN\s+GROUP\s*\(\s*ORDER\s+BY\s+([^)]+?)\s*\)"
        r"\s*OVER\s*\(\s*PARTITION\s+BY\s+([^)]+?)\s*\)",
        r"quantile_cont(\2, \1) OVER (PARTITION BY \3)", sql, flags=re.I)
    sql = re.sub(
        r"PERCENTILE_CONT\s*\(\s*([\d.]+)\s*\)\s*WITHIN\s+GROUP\s*\(\s*ORDER\s+BY\s+([^)]+?)\s*\)"
        r"\s*OVER\s*\(\s*\)",
        r"quantile_cont(\2, \1) OVER ()", sql, flags=re.I)
    sql = sql.replace("[", "").replace("]", "")   # [dbo].[x], [Year] -> dbo.x, Year
    sql = re.sub(r"\bISNULL\s*\(", "COALESCE(", sql, flags=re.I)
    sql = re.sub(r"\bLEN\s*\(", "LENGTH(", sql, flags=re.I)
    sql = re.sub(r"\bSTDEV\s*\(", "STDDEV(", sql, flags=re.I)
    sql = re.sub(r"\bGETDATE\s*\(\s*\)", "CURRENT_DATE", sql, flags=re.I)
    sql = re.sub(r"\bN?VARCHAR\s*\(\s*\d+\s*\)", "VARCHAR", sql, flags=re.I)
    sql = re.sub(r"\bCHAR\s*\(\s*\d+\s*\)", "VARCHAR", sql, flags=re.I)
    return sql


def split_statements(sql):
    stmts, cur, i, in_str, in_line_comment, in_block = [], "", 0, None, False, False
    while i < len(sql):
        ch = sql[i]
        nxt = sql[i + 1] if i + 1 < len(sql) else ""
        if in_line_comment:
            cur += ch
            if ch == "\n":
                in_line_comment = False
        elif in_block:
            cur += ch
            if ch == "*" and nxt == "/":
                cur += nxt
                i += 1
                in_block = False
        elif in_str:
            cur += ch
            if ch == in_str:
                if nxt == in_str:      # escaped quote
                    cur += nxt
                    i += 1
                else:
                    in_str = None
        elif ch == "-" and nxt == "-":
            in_line_comment = True
            cur += ch
        elif ch == "/" and nxt == "*":
            in_block = True
            cur += ch
        elif ch in "'\"":
            in_str = ch
            cur += ch
        elif ch == ";":
            stmts.append(cur)
            cur = ""
        else:
            cur += ch
        i += 1
    if cur.strip():
        stmts.append(cur)
    return [s for s in stmts if s.strip()]


def load(path):
    with open(path, encoding="utf-8") as f:
        return f.read()
