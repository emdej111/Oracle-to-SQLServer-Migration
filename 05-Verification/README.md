# 05 - Verification: How Do I Know It Is the Same?

Nobody asks whether the code was translated. The question is how it is known that the results are the same.

Both databases ran every check in this folder. The numbers below are the real output of `compare.py`.

---

## The Result

| Check | Compared | Different |
|---|---:|---:|
| Row counts | 7 tables | 0 |
| SHA-256 of every row | 4240 rows | 0 |
| Business queries, 13 of them | 2187 lines | 101 + 1, both known |
| The same working day through the procedures | 3199 lines | 2, both known |
| **Unexpected differences** | | **0** |

Weights are compared with the 3 decimals that were agreed on. That is why the hashes are equal although 10 weights changed. The effect of this appears in B09 below.

---

## Files

| File | What it compares |
|---|---|
| `01-Row-Counts-*` | Number of rows per table |
| `02-Format-Rounds-*` | How the rows came to be written in the same way, round by round |
| `03-Table-Hashes-*` | SHA-256 of every row, and one number per table |
| `04-Checksum-Agg-SQLServer` | `CHECKSUM_AGG`, and why it cannot compare two databases |
| `05-Business-Queries-*` | 13 queries, row by row and in the same order |
| `06-Behaviour-*` | Create, allocate, pick, close and restock through the procedures |
| `07-Literal-Translation-*` | What the obvious translation would have returned |
| `compare.py` | Runs both sides at the same time and compares line by line |

---

## The Hard Part: Writing Two Rows the Same Way

A hash makes the comparison short, not easy. It says *equal* or *different* and nothing else. If one row is written `0.5` in one database and `.5` in the other, their hashes have nothing in common. **All the work is in the format, and the hash comes last.**

It took **nine rounds** until equal rows also looked equal. Before the first round, two runs stopped with error 451, because binary codes and normal texts cannot be joined without choosing one collation. After that, no round failed with an error. They only showed differences.

Rows that still differ after each round:

| Round | What was changed | Items (120) | Stock (360) | Orders (600) |
|---:|---|---:|---:|---:|
| 1 | Nothing, `\|\|` became `+` | 120 | 360 | 600 |
| 2 | `CONCAT` instead of `+` | 120 | 360 | 600 |
| 3 | One format for dates | 120 | 360 | 42 |
| 4 | One format for numbers, 6 decimals | 10 | 30 | 42 |
| 5 | The decimals agreed on per column | 0 | 30 | 42 |
| 6 | `NULL` and end of row marked, **hash** over `NVARCHAR` | 120 | 360 | 600 |
| 7 | Hash over `VARCHAR` | 12 | 72 | 0 |
| 8 | Hash over UTF-8 | 0 | 72 | 0 |
| 9 | Dates as `VARCHAR(19)` | 0 | 0 | 0 |

The data was the same in all nine rounds. Rounds 1 to 8 were planned to show one cause at a time. **Round 9 was not planned.** The first full comparison reported 72 stock rows and 75 picking tasks as different, and the reason was my own format.

### What each one needed

| Topic | Problem | Solution |
|---|---|---|
| **Decimals** | Oracle writes `.5` and `138.8`, SQL Server `0.500` and `138.80` | `TO_CHAR(x, 'FM9999999990.000')` and `CAST(x AS DECIMAL(19, 3))`. The number of decimals is a decision per column. With 6 decimals the 10 endless weights stay different |
| **Date and time** | Oracle's default is `DD-MON-RR`, without a time. Two different times would look equal | `YYYY-MM-DD HH24:MI:SS` and style 120 |
| **`NULL`** | Joined as empty text it cannot be told from `''`, and with `+` the whole row disappears | The marker `<NULL>` on both sides. It must not occur in the data |
| **`NULL` in a date** | `ISNULL(CONVERT(CHAR(19), x, 120), '<NULL>')` returns the marker filled up to 19 characters. `ISNULL` keeps the type of its first argument | `VARCHAR(19)`. 72 and 75 rows |
| **Space at the end** | SQL\*Plus cut it off while printing, `sqlcmd` did not. 30 lots and 42 notes looked different, although both databases hold the same text | The sign `\|` at the end of every row, so that the space is no longer at the end |
| **Upper and lower case** | Never appears as a difference, which is the danger. A comparison inside SQL Server with the default collation calls `cust-024` and `CUST-024` equal | Nothing is converted with `UPPER`, and `compare.py` compares exactly. `CHECKSUM` returns the same number for both, `BINARY_CHECKSUM` and `HASHBYTES` do not |
| **Letters outside ASCII** | A hash works on bytes. `é` is one byte in the code page of the database, two in UTF-8 and two others in `NVARCHAR` | Converted to a UTF-8 collation before the hash, because the Oracle database stores UTF-8 |

Three rules follow:

1. **Compare readable text first and the hash last.** A difference in text shows its cause, a hash does not.
2. **A difference is not yet an error in the data.** Here only the 10 weights in round 4 were a real change of the data, and that change was decided. Everything else came from the format or from the tool.
3. **Equality needs a test too.** Two rows were changed on purpose, one by a space at the end and one by a single second. `compare.py` reported both and ended with exit code 1.

### Why not `CHECKSUM_AGG`?

Oracle has no function with the same algorithm, so its result can only be compared between two SQL Server databases. It also misses things: a pair of equal rows returns 0, whether the value is 7 or 9. `04-Checksum-Agg-SQLServer.sql` shows both. For the comparison between the databases, SHA-256 is used on both sides.

---

## Where the Results Do Not Match

This is the most valuable part. A migration where everything matches at once was either trivial or not checked well.

### Differences that remain

| Where | Oracle | SQL Server | Reason |
|---|---|---|---|
| **B09**, weight per order | `SO-000007`: 745.553 | 745.550 | **Expected, from a decision in folder 03.** Weights have 3 decimals. 101 of 600 orders change, by 0.003 at most |
| **B13**, status of `'SO-000401 '` | `UNKNOWN` | `ALLOCATED` | **Expected, accepted.** SQL Server ignores a space at the end. Lots are protected against it, order numbers are not |
| **A09**, work of the caller after a failed call | Still there (99) | Gone (6) | **Expected, from a decision in folder 03.** `XACT_ABORT ON` ends the whole transaction |
| **A10**, id of a new order | 2229 in one run | 609 in the same run | **Expected.** A sequence never rolls back, so the value depends on how many tests ran before and changes from run to run. Nothing may depend on it |

No remaining difference is an error of the translation. The only error that the comparison found was in the comparison itself (round 9).

### Differences that would exist with a literal translation

These are translation errors that did **not** get into folder 03. `07-Literal-Translation-SQLServer.sql` writes them on purpose, to measure what they would have done. None of them raises an error.

| Query | What the literal translation does | Wrong |
|---|---|---|
| L01, next 30 orders | `NULL` priority comes first | All 30 places, `SO-000434` instead of `SO-000432` is first |
| L02, stock labels | `+` instead of `\|\|` | 120 of 360 labels are `NULL` |
| L03, stock per lot | `'LOT-04'` and `'LOT-04 '` become one lot | 12 lots instead of 15 |
| L04, orders per customer | `CUST-024` and `cust-024` become one customer | 40 customers instead of 66 |
| L05, share of picked pieces | Quantities as `INT` | 12 orders show 0.00 instead of about 0.86 |
| L06, orders in a period | Column as `DATE` | 50 orders instead of 41 |
| L07, name of the carrier | `CASE x WHEN NULL` | 120 orders are `Standard` instead of `Unassigned` |

---

## How to Run

Both containers have to run and the data has to be loaded, see folders [`01`](../01-Source-Oracle/) and [`03`](../03-Target-SQLServer/). Python 3.9 or newer is enough, without additional packages.

```bash
05-Verification/compare.py
```

The raw output of both sides is written to `05-Verification/output/`, which is not part of the repository.

---

## What to Notice

- **`VW_LATE_ORDERS` depends on today's date.** On another day it returns other rows. `compare.py` starts both sides at the same moment, and B05 found the same 200 orders with the same number of days. A run around midnight could still differ.
- **The behaviour check matters more than the hashes.** Equal rows prove that the load was correct. They say nothing about the code. `06-Behaviour` runs 171 orders through both versions and compares every task down to the bin.
- **Equal results prove equality for this data.** A case that does not occur in the data was not tested.
