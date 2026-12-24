/* Cumulative default rate by origination year and months on book.
   A loan enters the denominator at month m only when it has been observed for
   at least m months, which is what stops young vintages from looking safe. */
SELECT VintageYear,
       MonthsOnBook,
       SUM(Loans)                                                    AS loans_exposed,
       SUM(Defaults)                                                 AS defaults,
       CAST(100.0 * SUM(Defaults) / NULLIF(SUM(Loans), 0) AS DECIMAL(6,2)) AS cum_default_rate_pct
FROM mart.VintageSnapshot
GROUP BY VintageYear, MonthsOnBook
ORDER BY VintageYear, MonthsOnBook;
