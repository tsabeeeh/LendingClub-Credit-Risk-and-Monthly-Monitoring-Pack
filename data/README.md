# Source data

**Dataset:** LendingClub accepted loans, public extract `accepted_2007_to_2018Q4.csv`
(Kaggle: `wordsforthewise/lending-club`; the file is LendingClub's own published loan-level export).

Pulled **2026-12-24** from a public mirror of that release
(`https://huggingface.co/datasets/codesignal/lending-club-loan-accepted`).
The file is 1,675,133,810 bytes, 151 columns, 2,260,701 loan rows.

## The 34 columns staged

```
id, loan_amnt, funded_amnt, term, int_rate, installment, grade, sub_grade, emp_length,
home_ownership, annual_inc, verification_status, issue_d, loan_status, purpose, addr_state,
dti, delinq_2yrs, fico_range_low, fico_range_high, inq_last_6mths, mths_since_last_delinq,
open_acc, pub_rec, revol_bal, revol_util, total_acc, initial_list_status, out_prncp,
total_pymnt, total_rec_prncp, recoveries, last_pymnt_d, last_pymnt_amnt
```

`data/raw/loans_extract.csv` (or `.parquet`) is these 34 columns in this order, cut from the original
file. The file is not committed: it is 1.6 GB and the licence belongs to the publisher.

## Sampling

- Population: loans issued 2013-01 to 2017-12 (1,669,524 loans).
- Sample rule: `CAST(RIGHT(id,1) AS INT) % 4 = 0` -> 501,586 loans (30.0%).
- Deterministic and portable: the same rule in SQL Server and in the reference run returns the same rows.
- 33 rows in the extract carry a non-numeric loan id and are dropped by a `TRY_CAST` guard.

## Known characteristics

- `issue_d` and `last_pymnt_d` are month-year strings (`Dec-2013`) and are parsed to dates at load.
- `term` is `" 36 months"` with a leading space; parsed to an integer.
- 481 defaulted loans have no last payment date, so they cannot be placed on a vintage curve.
- DTI is missing for 0.04% of loans; those are banded `Unknown` and excluded from the DTI matrix.
- The `desc` column in the original file contains unquoted commas. The extract is read with the full
  151-column schema so that rows cannot shift; the 34-column cut was taken from that parse.
