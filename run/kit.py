"""Shared helpers for the portable run harness (DuckDB).

The SQL Server artifacts under sql/ are the deliverable. This harness executes
the *same* SQL text on DuckDB so results can be reproduced without a SQL Server
licence: DDL is translated by ddl_to_duck(), ETL and analysis statements by
tsql2duck.translate().
"""
import re
import os
import duckdb
import tsql2duck as t2d

TYPE_MAP = [
    (r"\bNVARCHAR\b", "VARCHAR"),
    (r"\bNCHAR\b", "VARCHAR"),
    (r"\bDATETIME2\b", "TIMESTAMP"),
    (r"\bDATETIME\b", "TIMESTAMP"),
    (r"\bSMALLDATETIME\b", "TIMESTAMP"),
    (r"\bBIT\b", "BOOLEAN"),
    (r"\bMONEY\b", "DECIMAL(18,4)"),
    (r"\bTINYINT\b", "SMALLINT"),
]


def ddl_to_duck(sql):
    sql = re.sub(r"\[dbo\]\.", "dbo.", sql, flags=re.I)
    sql = sql.replace("[", "").replace("]", "")
    sql = re.sub(r"(?im)^[ \t]*GO[ \t]*;?[ \t]*$", "", sql)
    sql = re.sub(r"(?im)^[ \t]*USE[ \t]+\w+[ \t]*;?[ \t]*$", "", sql)
    # idempotency guards -> plain DROP TABLE IF EXISTS
    sql = re.sub(r"IF\s+OBJECT_ID\s*\(\s*N?'[^']+'\s*,\s*'U'\s*\)\s+IS\s+NOT\s+NULL\s+DROP\s+TABLE\s+([\w\.]+)\s*;?",
                 r"DROP TABLE IF EXISTS \1;", sql, flags=re.I)
    sql = re.sub(r"IF\s+OBJECT_ID\s*\(.*?\n", "", sql, flags=re.I)
    # IDENTITY surrogate keys -> shared sequence default
    sql = re.sub(r"\bINT\s+IDENTITY\s*\(\s*1\s*,\s*1\s*\)",
                 "INTEGER DEFAULT nextval('seq_global')", sql, flags=re.I)
    sql = re.sub(r"\bBIGINT\s+IDENTITY\s*\(\s*1\s*,\s*1\s*\)",
                 "BIGINT DEFAULT nextval('seq_global')", sql, flags=re.I)
    for pat, rep in TYPE_MAP:
        sql = re.sub(pat, rep, sql, flags=re.I)
    sql = re.sub(r"\bVARCHAR\s*\(\s*(MAX|\d+)\s*\)", "VARCHAR", sql, flags=re.I)
    sql = re.sub(r"\bTIMESTAMP\s*\(\s*\d+\s*\)", "TIMESTAMP", sql, flags=re.I)
    return sql


def connect(db_path, memory="700MB"):
    if os.path.exists(db_path):
        os.remove(db_path)
    con = duckdb.connect(db_path)
    con.execute(f"SET memory_limit='{memory}'; SET threads=1; SET preserve_insertion_order=false;")
    con.execute("SET temp_directory='/tmp/ducktmp';")
    con.execute("CREATE SCHEMA IF NOT EXISTS dbo;")
    con.execute("CREATE SEQUENCE IF NOT EXISTS seq_global START 1;")
    return con


def run_script(con, path, verbose=True):
    """Execute a T-SQL script on DuckDB. Returns the last result set (or None)."""
    sql = t2d.translate(t2d.load(path))
    last = None
    for stmt in t2d.split_statements(sql):
        cur = con.execute(stmt)
        if cur.description:
            last = cur
    return last


def parse_columns(ddl_text, table):
    """Return [(column, duckdb_type)] for CREATE TABLE dbo.<table> in ddl_text."""
    m = re.search(r"CREATE\s+TABLE\s+(?:dbo\.)?" + re.escape(table) + r"\s*\(", ddl_text, re.I)
    if not m:
        raise ValueError("table not found in DDL: " + table)
    start = ddl_text.index("(", m.start())
    depth, j = 0, start
    while True:
        ch = ddl_text[j]
        if ch == "(":
            depth += 1
        elif ch == ")":
            depth -= 1
            if depth == 0:
                break
        j += 1
    body = ddl_text[start + 1:j]
    cols = []
    for raw in t2d.split_statements(body.replace("\n", " ")) if False else _split_top(body):
        raw = raw.strip()
        if not raw or raw.upper().startswith(("PRIMARY KEY", "CONSTRAINT", "UNIQUE", "FOREIGN")):
            continue
        mm = re.match(r"\[?(\w+)\]?\s+([A-Za-z0-9_]+(?:\s*\(\s*\d+\s*(?:,\s*\d+\s*)?\))?)", raw)
        if not mm:
            continue
        name, typ = mm.group(1), mm.group(2)
        for pat, rep in TYPE_MAP:
            typ = re.sub(pat, rep, typ, flags=re.I).strip()
        typ = re.sub(r"\s+", " ", typ)
        if typ.upper() in ("VARCHAR",):
            typ = "VARCHAR"
        cols.append((name, typ))
    return cols


def _split_top(body):
    parts, depth, cur, in_str = [], 0, "", None
    for ch in body:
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
    parts.append(cur)
    return parts


def load_file(con, table, path, ddl_text=None):
    """Load a CSV or parquet file into a staging table, casting to the DDL types."""
    if path.endswith(".parquet"):
        return _load(con, table, path, ddl_text, reader="read_parquet('%s')" % path)
    return load_csv(con, table, path, ddl_text=ddl_text)


def _load(con, table, path, ddl_text, reader):
    cols = parse_columns(ddl_text, table)
    names = ", ".join(c for c, _ in cols)
    exprs = ", ".join(
        "CAST(NULLIF(TRIM(CAST(\"%s\" AS VARCHAR)), '') AS %s) AS \"%s\"" % (c, ty, c) for c, ty in cols
    )
    con.execute("INSERT INTO dbo.%s (%s) SELECT %s FROM %s" % (table, names, exprs, reader))
    return con.execute("SELECT count(*) FROM dbo.%s" % table).fetchone()[0]


def load_csv(con, table, csv_path, ddl_text=None, delim=",", extra=""):
    """INSERT a CSV into an already-created staging table, casting to the DDL types."""
    cols = parse_columns(ddl_text, table)
    names = ", ".join(c for c, _ in cols)
    exprs = ", ".join(
        "CAST(NULLIF(TRIM(\"%s\"), '') AS %s) AS \"%s\"" % (c, ty, c) for c, ty in cols
    )
    sql = (
        "INSERT INTO dbo.%s (%s) SELECT %s FROM read_csv('%s', header=true, "
        "all_varchar=true, delim='%s'%s)" % (table, names, exprs, csv_path, delim, extra)
    )
    con.execute(sql)
    return con.execute("SELECT count(*) FROM dbo.%s" % table).fetchone()[0]
