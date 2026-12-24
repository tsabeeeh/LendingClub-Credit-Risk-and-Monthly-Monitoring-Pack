# Power BI build specification - credit risk pack

Report: **Credit risk pack**. Four pages. Model: `FactLoans` plus the six dimensions,
`VintageSnapshot` imported as a separate aggregated table.

## Model setup

| Item | Setting |
|---|---|
| Storage mode | Import for the dimension and mart tables; DirectQuery optional for `FactLoans` if the warehouse is always available |
| Date table | `DimDate` marked as date table, related to `FactLoans[IssueDateKey]` |
| Horizon parameter | `Horizon`, integer 6-36, default 24, feeds `Default Rate at Horizon` |
| Relationships | `DimGrade`, `DimPurpose`, `DimState`, `DimTerm`, `DimLoanStatus` to `FactLoans` on their surrogate keys; `VintageSnapshot` has no relationship (it is already grouped) |
| RLS | `DimState[Region]` filter for a regional reader; no row-level rules in this version |

## Page 1 - Book at a glance

| # | Visual | Fields | Notes |
|---|---|---|---|
| 1.1-1.4 | Cards | `Loans in Book`, `Funded Amount`, `Default Rate at Horizon`, `Loss Given Default` | the four numbers the pack leads with |
| 1.5 | Line and clustered column | axis `DimDate[YearQuarter]`; column `Loans in Book`; line `Default Rate 12m` | origination volume against early default |
| 1.6 | Text box | cut-off date and the definition of default used | must appear on every page |

## Page 2 - Vintage curves

| # | Visual | Fields | Notes |
|---|---|---|---|
| 2.1 | Line chart | axis `VintageSnapshot[MonthsOnBook]`, legend `VintageSnapshot[VintageYear]`, value `Cumulative Default Rate` | the core visual; one line per origination year |
| 2.2 | Matrix | rows `VintageQuarter`, columns `MonthsOnBook`, value `Cumulative Default Rate` | conditional formatting, 3-colour scale; this is the heat map a risk committee reads |
| 2.3 | Card | `Vintage Age Months` for the selected vintage | stops a reader comparing a 9-month vintage with a 36-month one |
| 2.4 | Slicer | `VintageSnapshot[VintageYear]` | syncs with 2.1 and 2.2 |

## Page 3 - Grade, DTI and expected loss

| # | Visual | Fields | Notes |
|---|---|---|---|
| 3.1 | Clustered bar | axis `DimGrade[Grade]`, value `Default Rate at Horizon` | sorted by grade, not by value |
| 3.2 | Matrix | rows `DimGrade[Grade]`, columns `FactLoans[DtiBand]`, value `Default Rate at Horizon` | the cut analysis; conditional formatting on |
| 3.3 | Scatter | x `Average Loan Size`, y `Loss Given Default`, size `Loans in Book`, legend `DimGrade[Grade]` | shows severity rising with grade |
| 3.4 | Bar | axis `DimGrade[Grade]`, value `Expected Loss` | with a reference line for the book average |

## Page 4 - Early warning

| # | Visual | Fields | Notes |
|---|---|---|---|
| 4.1 | Column | axis `DimDate[YearQuarter]`, value `Default Rate 12m` | colour rule: red when `Early Warning Flag = "FLAG"` |
| 4.2 | Table | `VintageQuarter`, `Default Rate 12m`, `Trailing 4Q Default Rate`, `Early Warning Flag` | the list a reviewer works through |
| 4.3 | Card | count of flagged vintages | zero is a valid and expected result most months |

## Standards

- Definition of default, the cut-off date and the sample statement appear on every page footer.
- Percentages to two decimals; amounts in USD with thousands separators.
- No page may show a vintage metric without its months-on-book context.
- The pack is read in Power BI Service; the HTML in `automation/output/` is the archival copy.
