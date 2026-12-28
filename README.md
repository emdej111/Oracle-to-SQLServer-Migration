# Oracle to SQL Server Migration

A small warehouse system in legacy Oracle, translated to SQL Server. Every decision is explained, every trap is shown on data, and the results of both databases are compared line by line.

---

## Why This Repository Exists

My other repositories show that I can work with SQL Server. They do not show that I can take an existing Oracle system and bring it there. That is separate work: the syntax is the small part, and the large part is everything that keeps running and returns something else.

Three and a half years working with Oracle databases in warehouse logistics, now moving to SQL Server. This repository is where I worked out what actually changes between the two.

The schema covers warehouse operations: orders for shipping, locations, stock, picking tasks and an event log. **It is an invented, typical example. It is not taken from any real system, and all data is made up.**

---

## The Four Repositories

They belong together, and each one shows a different part of the work with databases:

1. [SQL-Portfolio-AdventureWorks2022](https://github.com/emdej111/SQL-Portfolio-AdventureWorks2022): I can work with a database that somebody else built.
2. [Database-Design-Mastery](https://github.com/emdej111/Database-Design-Mastery): I can design my own.
3. [SmartInventory-Operations](https://github.com/emdej111/SmartInventory-Operations): I can keep it running.
4. **[Oracle-to-SQLServer-Migration](https://github.com/emdej111/Oracle-to-SQLServer-Migration)** (this one): I can move a system from one database to another.

---

## Does Oracle Really Run?

**Yes.** Both sides were executed, and the comparison is measured.

| Side | Version | Container |
|---|---|---|
| Source | Oracle AI Database 26ai Free (23.26.4) | `gvenzl/oracle-free:slim-faststart` |
| Target | SQL Server 2022 Developer | `mcr.microsoft.com/mssql/server:2022-latest` |

Oracle Free is a current version. The source code uses only old syntax, but it was not tested on an old Oracle server.

---

## Folders

| Folder | What it shows |
|---|---|
| [`01-Source-Oracle`](01-Source-Oracle/) | The legacy system: tables, sequences, triggers, views and a PL/SQL package |
| [`02-Analysis`](02-Analysis/) | What has to change, how often it occurs and how risky it is |
| [`03-Target-SQLServer`](03-Target-SQLServer/) | The translated system and the transfer of the data |
| [`04-Translation-Reference`](04-Translation-Reference/) | 30 tasks in both languages with their results, `CONNECT BY` in detail |
| [`05-Verification`](05-Verification/) | The proof that the results are equal, and the list of places where they are not |
| [`06-Traps`](06-Traps/) | Thirteen differences, most of them without an error message |
| [`07-What-I-Would-Check`](07-What-I-Would-Check/) | The queries that find these traps in an unknown database before a migration |

`tools/` contains two small scripts that run a SQL file in one of the containers.

---

## The Numbers

**44 objects** were classified before the translation:

| Group | Objects | Meaning |
|---|---:|---|
| Mechanical | 13 | One construct replaces another |
| Decision | 15 | Several ways, one has to be chosen and explained |
| Dangerous | 16 | The obvious translation runs and gives another result |

8 of the 12 package routines are dangerous. The risk is in the code, not in the tables.

**The comparison** of both databases:

- 4240 rows are equal by SHA-256, with weights rounded to 3 decimals as agreed.
- 13 business queries and one complete working day through the procedures: 0 unexpected differences.
- 4 known differences remain, and each one is explained.
- It took 9 rounds until equal rows were also written equally. This was the real work, not the hash.

**Three findings worth reading:**

- 67 log messages would have become `NULL` completely, because the carrier is missing ([trap 2](06-Traps/README.md#trap-2)).
- For 72 of 120 items the picker would have been sent to another bin first, while every total stayed correct ([trap 7](06-Traps/README.md#trap-7)).
- 10 weights cannot be stored exactly in any `DECIMAL`. How to round them is a question for the client ([folder 03](03-Target-SQLServer/README.md#an-assumption-not-a-fact-the-weight)).

---

## Which Kind of Migration Is This?

| Kind | What it means | Here |
|---|---|:---:|
| Schema migration | The structure of a database changes while the application keeps using it | |
| Homogeneous migration | The same database product moves to another server or version | |
| **Heterogeneous migration** | **The database product changes, and code, types and behaviour have to be translated** | **Yes** |
| Data migration into another schema | The rows move into tables with a different structure and have to be mapped | |
| Migration to the cloud | The database moves to a managed service with its own limits and costs | |
| Merging or splitting databases | Several databases become one, or one becomes several, and keys and ownership have to be settled | |

---

## How to Run

You need Docker, Bash and Python 3.9 or newer. Choose your own passwords. All commands run from the root of the repository.

1. Start both containers. **Port 1433 must be free.**

   ```bash
   docker run -d --name oracle-warehouse \
     -e ORACLE_PASSWORD='<password>' -e APP_USER=WAREHOUSE_APP -e APP_USER_PASSWORD='<password>' \
     gvenzl/oracle-free:slim-faststart

   docker run -e "ACCEPT_EULA=Y" -e "MSSQL_SA_PASSWORD=<password>" -e "MSSQL_PID=Developer" \
     -p 1433:1433 --name sql2022 -d mcr.microsoft.com/mssql/server:2022-latest
   ```

   Wait until `docker logs oracle-warehouse` shows `DATABASE IS READY TO USE`.

2. Create the source. **Tables of an earlier run are dropped.** Expected: 14 lines with `OK`.

   ```bash
   tools/run-oracle.sh 01-Source-Oracle/0*.sql
   ```

3. Create the target in the new database `WarehouseOps`. **Tables of an earlier run are dropped.**

   ```bash
   tools/run-sqlserver.sh 03-Target-SQLServer/0[1-6]*.sql
   ```

4. Transfer the rows. Expected: 4240 exported rows.

   ```bash
   03-Target-SQLServer/transfer-data.sh
   ```

5. Test the target. Expected: 24 lines with `OK`.

   ```bash
   tools/run-sqlserver.sh 03-Target-SQLServer/09-Smoke-Test.sql
   ```

6. Compare both sides. Expected: `Unexpected differences: 0`.

   ```bash
   05-Verification/compare.py
   ```

Folders 02, 04, 06 and 07 can then be run in any order, as described in their README.

The scripts read the passwords from the containers, so they are not typed into a command and not stored in the repository.

---

## Limitations

- **Small data.** 4240 rows are written as single `INSERT` statements. Large volumes need `bcp`, `BULK INSERT` or SSIS, and were not tested.
- **No cutover.** How long the system stands still, how changes are carried over during the move and how to go back are not covered.
- **No SSMA.** Microsoft's SQL Server Migration Assistant for Oracle does part of this work automatically. It was not used here and not compared with the manual translation.
- **No performance comparison.** Only results were compared, not run times or execution plans.
- **Little simultaneous access.** Trap 13 shows one writer and one reader. The procedures were not tested under load. A known weakness of the source, two sessions that promise the same stock, was kept and described, but not tested.
- **Not covered:** jobs, database links, materialized views, partitions, object types, LOB columns, users and rights.
- **Equal for this data.** A case that does not occur in the data was not compared.
