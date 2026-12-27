# Portfolio Project 1 — Gym Database

You are the database developer for **PulseFit**, a small (made-up) fitness club.
Right now they track everything in spreadsheets. Your job is to design and build the database that replaces them.

**You write all the SQL.** After each step, send it to me and I'll review it like a senior developer would: what's good, what's wrong, what an interviewer would ask about it.

Use a new database called **`GymDB`**, not `SqlTrainingDB`. That way, rebuilding the video lessons never touches your project.

---

## The business rules (your requirements)

Read these carefully. Every rule should end up as a table, a column, a constraint or a procedure check.

**Members**
1. A member has a first name, last name, email, phone (optional), date of birth and join date.
2. No two members can share an email.
3. Members must be at least 16 years old when they join.

**Plans and memberships**
4. PulseFit sells plans: *Basic*, *Standard* and *Premium*. Each plan has a monthly price and a limit on classes per week. Basic includes **no** classes.
5. A member buys a plan for a period (a start date and an end date). Over the years, a member can have many memberships, but **only one active at a time**.
6. A membership can be *Active*, *Expired* or *Cancelled*.

**Payments**
7. Every payment belongs to one member and one membership. It has an amount, a date and a method (*Card*, *Cash* or *Bank transfer*).
8. Amounts must be greater than zero.

**Trainers, rooms and classes**
9. Trainers have a name, a specialty, a hire date and an hourly rate.
10. Class types are things like *Yoga*, *Spin* and *HIIT*. Each has a length in minutes.
11. A **class session** is one class type, taught by one trainer, in one room, at a specific date and time. Each session has a capacity. A room can't hold more people than its own capacity.

**Bookings and visits**
12. Members book class sessions. A member can't book the same session twice.
13. A session can't be booked beyond its capacity.
14. Only members with an active plan that includes classes can book.
15. A booking can be cancelled. After the class, we record whether the member actually attended.
16. Every time a member walks in the door, we record a check-in (date and time).

---

## Step 1 — Find the entities (no SQL yet)

From the rules above, write down:
- the **entities** (these become your tables),
- the main **attributes** of each one,
- the **relationships** between them (one-to-many or many-to-many).

Write it in plain words, like `Member 1 —— many Membership`.

<details><summary>Hint (open only if you're stuck)</summary>

You should find about 9 entities. One of the many-to-many relationships needs a "bridge" table in the middle. Which two things have a many-to-many relationship, and what extra facts belong on the bridge?
</details>

**Send me:** your list. We fix the design *before* writing code, because changing a design is cheap on paper and expensive in SQL.

---

## Step 2 — Draw the ER diagram

Draw the tables, their primary keys and foreign keys, and the lines between them. Use either:
- [dbdiagram.io](https://dbdiagram.io) (free, typed text turns into a diagram), or
- a Mermaid `erDiagram` block in your README (GitHub draws it for you).

**Send me:** a screenshot or the diagram text.

*Lessons to review: 05 (keys, normalization).*

---

## Step 3 — Create the tables → `sql/01_create_tables.sql`

- `CREATE DATABASE GymDB`, then one `CREATE TABLE` per entity.
- Use a sensible data type for every column (money is not `FLOAT`).
- Add `PRIMARY KEY`, `FOREIGN KEY`, `UNIQUE`, `CHECK`, `DEFAULT` and `NOT NULL` wherever a business rule asks for one.
- Next to each constraint, add a comment naming the rule number it enforces, like `-- Rule 2`.
- Make the script re-runnable: drop and recreate the database at the top.

*Lessons to review: 05.*

---

## Step 4 — Add sample data → `sql/02_insert_data.sql`

Insert realistic data, and include the awkward cases on purpose. Good test data is what catches bugs:
- about 15 members, including one with no phone and one who has never booked a class
- a member with an expired membership and then a newer active one
- a session that is completely full
- a booking that was cancelled, and one where the member didn't show up
- a member who hasn't checked in for over 30 days

Then try to insert data that **breaks** the rules (a duplicate email, a negative payment, a 14-year-old). Each insert should fail. Keep those attempts in the file, commented out, as proof your constraints work.

*Lessons to review: 04.*

---

## Step 5 — Answer the business questions → `sql/03_reports.sql`

The manager wants answers. Write one query for each:

1. Every member with their current active plan name and end date.
2. Memberships ending in the next 14 days (who should we call about renewing?).
3. Revenue per month for the last 6 months.
4. Class types ranked by number of bookings (cancelled ones don't count).
5. Fill rate of each session, as a percent of its capacity.
6. Each trainer's sessions taught and average attendance.
7. Members who haven't checked in for 30+ days (people about to leave).
8. No-show rate per member: booked, not cancelled, didn't attend.
9. Each member's visits per month, and their rank within that month.
10. Members who have never booked a class.

*Lessons to review: 03, 06, 07, 08.*

---

## Step 6 — Build the logic → `sql/04_objects.sql`

| Object | What it must do |
|---|---|
| `vw_UpcomingSchedule` | Upcoming sessions with class, trainer, room, time and seats left. |
| `fn_ActivePlan(@MemberID)` | Returns the member's active plan (or nothing). |
| `usp_AddMember` | Adds a member, their first membership and the first payment. **All three succeed together, or none do** (a transaction). |
| `usp_BookClass @MemberID, @SessionID` | Enforces rules 12–14. When a rule fails, it raises a clear error, e.g. *"Session is full"*. Uses `TRY/CATCH`. |
| `usp_CancelBooking` | Marks a booking cancelled. It doesn't delete it, so the history stays. |
| One trigger (your choice) | For example, log every membership status change to an audit table. |

Test every object with good input **and** with input that should be refused.

*Lessons to review: 04 (transactions), 09.*

---

## Step 7 — Make it fast → `sql/05_indexes.sql`

- Add indexes on the foreign keys and on the columns your reports filter by.
- For one report query, compare `SET STATISTICS IO ON` before and after the index. Write the numbers down.
- Make sure no `WHERE` clause wraps a column in a function (keep it SARGable).

*Lessons to review: 10.*

---

## Step 8 — Ship it to GitHub

Your repo should contain:

```
gym-database/
├── README.md          ← what this is, the ER diagram, how to run it, sample results
└── sql/
    ├── 01_create_tables.sql
    ├── 02_insert_data.sql
    ├── 03_reports.sql
    ├── 04_objects.sql
    └── 05_indexes.sql
```

The README is what a recruiter actually reads. Explain one design decision you made and *why* (for example, why you cancel bookings instead of deleting them).

---

## Checklist

- [x] 1. Entities and relationships (reviewed)
- [x] 2. ER diagram (reviewed)
- [x] 3. Tables and constraints (reviewed)
- [x] 4. Sample data and rule-breaking tests (reviewed)
- [x] 5. 10 report queries (reviewed)
- [x] 6. View, function, procedures and trigger (reviewed)
- [x] 7. Indexes, with before/after numbers
- [x] 8. On GitHub with a README
