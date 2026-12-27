# PulseFit Gym Database (SQL Server)

A relational database for a fictional fitness club, designed and built from a set of business rules: members, memberships, payments, classes, bookings and check-ins.

The database **enforces the business rules itself**. A booking for a full class, a second active membership or a negative payment is refused by the database, whatever application sends it.

**Tech:** Microsoft SQL Server, T-SQL. Tables, constraints, views, functions, stored procedures, triggers, transactions, indexes.

---

## Entity-relationship diagram

![ER diagram](er_diagram.png)

<details><summary>Text version of the diagram (Mermaid)</summary>

```mermaid
erDiagram
    Member       ||--o{ Membership   : has
    Plan         ||--o{ Membership   : "sold as"
    Membership   ||--o{ Payment      : "paid by"
    Member       ||--o{ Booking      : makes
    ClassSession ||--o{ Booking      : "booked in"
    Member       ||--o{ CheckIn      : records
    ClassType    ||--o{ ClassSession : "scheduled as"
    Trainer      ||--o{ ClassSession : teaches
    Room         ||--o{ ClassSession : hosts

    Member {
        int member_id PK
        varchar email UK
        date date_of_birth
        date join_date
    }
    Plan {
        int plan_id PK
        varchar name UK
        decimal monthly_price
        int class_limit_per_week
    }
    Membership {
        int membership_id PK
        int member_id FK
        int plan_id FK
        date start_date
        date end_date
        varchar status
    }
    Payment {
        int payment_id PK
        int membership_id FK
        decimal amount
        date payment_date
        varchar payment_method
    }
    ClassSession {
        int session_id PK
        int class_type_id FK
        int trainer_id FK
        int room_id FK
        datetime2 session_date_time
        int capacity
    }
    Booking {
        int booking_id PK
        int member_id FK
        int session_id FK
        varchar status
        bit attended
    }
    CheckIn {
        int checkin_id PK
        int member_id FK
        datetime2 checkin_date_time
    }
    Trainer {
        int trainer_id PK
        decimal hourly_rate
    }
    ClassType {
        int class_type_id PK
        int length_in_minutes
    }
    Room {
        int room_id PK
        int capacity
    }
```

</details>

10 tables in third normal form. `Booking` is the bridge table for the many-to-many between members and class sessions.

---

## How each business rule is enforced

| Business rule | How it's enforced |
|---|---|
| Unique email per member | `UNIQUE` constraint |
| Members must be 16+ when they join | `CHECK (join_date >= DATEADD(YEAR, 16, date_of_birth))` |
| Payments must be positive; fixed payment methods | `CHECK` constraints |
| Only **one active membership** per member | Filtered unique index `WHERE status = 'Active'` |
| A member can't book the same class twice | `UNIQUE (member_id, session_id)` |
| A session can't be bigger than its room | Trigger (a `CHECK` can't read another table) |
| A class can't be overbooked | `usp_BookClass`, with row locking to stop two people taking the last seat |
| Only plans that include classes can book; weekly class limit | `usp_BookClass` |
| A new member, their membership and first payment are saved together or not at all | Transaction in `usp_AddMember` |
| Every membership status change is audited | `AFTER UPDATE` trigger writing to `MembershipStatusLog` |

---

## How to run it

Requires SQL Server 2016 or later (Developer or Express edition is fine). Run the scripts in order in SSMS or VS Code (mssql extension):

| Script | What it does |
|---|---|
| [`sql/01_create_tables.sql`](sql/01_create_tables.sql) | Creates `GymDB` and the 10 tables with all constraints. Re-runnable. |
| [`sql/02_insert_data.sql`](sql/02_insert_data.sql) | Sample data relative to today's date, including deliberate edge cases, plus 12 inserts that *should* fail. |
| [`sql/04_objects.sql`](sql/04_objects.sql) | View, function, 3 stored procedures, 2 triggers, with a commented test suite. |
| [`sql/05_indexes.sql`](sql/05_indexes.sql) | Indexes, plus a before/after performance test. |
| [`sql/03_reports.sql`](sql/03_reports.sql) | 10 business reports. |

---

## Business reports

[`sql/03_reports.sql`](sql/03_reports.sql) answers 10 questions a gym manager would ask:

1. Every member's current plan and end date
2. Memberships ending in the next 14 days (who to call about renewing)
3. Revenue per month for the last 6 months
4. Class types ranked by bookings
5. Fill rate of each session
6. Each trainer's sessions taught and average attendance
7. Members who haven't visited in 30+ days (at risk of leaving)
8. No-show rate per member
9. Each member's visits per month, ranked within the month
10. Members who have never booked a class

**Example: report 5, session fill rate**

| session_id | class_type_name | capacity | booked | fill_rate_percentage |
|---|---|---|---|---|
| 3 | HIIT | 4 | 4 | 100.0 |
| 7 | HIIT | 4 | 4 | 100.0 |
| 1 | Yoga | 15 | 6 | 40.0 |
| 2 | Spin | 12 | 4 | 33.3 |

*Insight: both full sessions are HIIT in the 6-person Small Studio. Moving HIIT to a bigger room would let more members join.*

---

## Performance: before and after indexing

SQL Server doesn't index foreign keys automatically, so I added indexes on every foreign key and on the columns the reports filter by.

To measure the effect, I loaded **200,000 check-ins** and timed the question *"show one member's visits in the last 30 days"* using `SET STATISTICS IO ON`:

| Version | Plan | Logical reads |
|---|---|---|
| No index | Clustered index scan | **570** |
| Index on `(member_id, checkin_date_time)` | Index seek | **6** (95× fewer) |
| Same index, but date wrapped in `DATEDIFF()` | Seek on member, then filter | **37** |

The last row shows why queries need to be **SARGable**: wrapping a column in a function stops the index being used on it. That version also returned 12 extra rows, because `DATEDIFF(DAY, ...)` counts midnights crossed, not 24-hour periods.

---

## Design decisions

- **Bookings are cancelled, not deleted.** Keeping the row preserves history for no-show and cancellation reports. When a member re-books a class they cancelled, the procedure reuses the old row, because the `UNIQUE (member_id, session_id)` constraint blocks a second one.
- **`Payment` links only to `Membership`, not to `Member`.** Storing `member_id` on both would allow a payment to point to one member and a membership belonging to another. The member is always reachable through the join.
- **Status values use `CHECK` constraints, not lookup tables.** There are only 3 fixed values, so a lookup table would add a join with no benefit.
- **`attended` is nullable.** `NULL` means the class hasn't happened yet, which is different from `0` (didn't show up).
- **Money uses `DECIMAL(8,2)`, never `FLOAT`**, to avoid rounding errors.
- **Sample data uses dates relative to today**, so reports like "ending in 14 days" still return results whenever the scripts are run.

## Future improvements

- Day passes for non-member visitors
- A scheduled job to mark memberships `Expired` automatically when their end date passes
- Waiting lists for full classes
