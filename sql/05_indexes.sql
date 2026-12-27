/* =========================================================
   PulseFit Gym Database - Step 7: indexes and performance
   Run after 01, 02 and 04.

   Part A measures the effect of an index on a large copy of
   the data inside a transaction, then ROLLS IT ALL BACK.
   Part B creates the real indexes.
   Open the Messages tab to see the STATISTICS IO numbers.
   ========================================================= */

USE GymDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* =========================================================
   PART A - before/after measurement
   GymDB only has ~40 check-ins, too few for an index to
   matter. So we add 200,000 fake check-ins (about 2 years of
   visits), measure, add the index, measure again - then
   ROLLBACK, which removes the fake rows and the test index.
   ========================================================= */
BEGIN TRANSACTION;

DROP INDEX IF EXISTS IX_CheckIn_Member_Time ON CheckIn;   -- start with no index (restored by ROLLBACK)

-- 200,000 check-ins spread over the 15 members, one every 5 minutes going back in time
INSERT INTO CheckIn (member_id, checkin_date_time)
SELECT TOP (200000)
       (ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) % 15) + 1,
       DATEADD(MINUTE, -5 * ROW_NUMBER() OVER (ORDER BY (SELECT NULL)), SYSDATETIME())
FROM sys.all_columns AS a
CROSS JOIN sys.all_columns AS b;

SET STATISTICS IO ON;

-- The question: "Show Ines's visits in the last 30 days" (a member's visit history screen)
PRINT '--- 1. BEFORE index ---';
SELECT checkin_date_time
FROM CheckIn
WHERE member_id = 9
  AND checkin_date_time >= DATEADD(DAY, -30, SYSDATETIME())
ORDER BY checkin_date_time DESC;
-- Measured: logical reads 570 = every page of the table (Clustered Index SCAN).
-- (On the first run you may also see a bigger CheckIn line with "Scan count 12":
--  that is SQL Server building statistics on the new rows, not this query.)

CREATE INDEX IX_CheckIn_Member_Time ON CheckIn (member_id, checkin_date_time);

PRINT '--- 2. AFTER index ---';
SELECT checkin_date_time
FROM CheckIn
WHERE member_id = 9
  AND checkin_date_time >= DATEADD(DAY, -30, SYSDATETIME())
ORDER BY checkin_date_time DESC;
-- Measured: logical reads 6 (Index SEEK - jumps straight to the rows). 95x fewer.

PRINT '--- 3. Same question, NOT SARGable (function on the column) ---';
SELECT checkin_date_time
FROM CheckIn
WHERE member_id = 9
  AND DATEDIFF(DAY, checkin_date_time, SYSDATETIME()) <= 30
ORDER BY checkin_date_time DESC;
-- Measured: logical reads 37 - 6x worse than #2. The index can only seek on member_id,
-- then it must test every one of Ines's ~13,000 visits. Wrapping the column in
-- a function hides it from the index.
-- Bonus bug: it returns 588 rows, not 576. DATEDIFF(DAY, ...) counts midnights
-- crossed, not 24-hour periods, so it isn't even the same question.

SET STATISTICS IO OFF;

ROLLBACK;   -- remove the 200,000 test rows and the test index
GO


/* =========================================================
   PART B - the real indexes
   SQL Server does NOT index foreign keys automatically, so
   joins and FK checks on them scan the whole table.
   Primary keys and UNIQUE constraints already have indexes.
   ========================================================= */

-- Membership: fn_ActivePlan and reports 1, 2, 10 look up a member's memberships.
-- (UX_Membership_OneActive only covers Active rows, so it can't serve every lookup.)
DROP INDEX IF EXISTS IX_Membership_Member ON Membership;
CREATE INDEX IX_Membership_Member
    ON Membership (member_id)
    INCLUDE (plan_id, status, start_date, end_date);

-- Report 2: active memberships ending soon
DROP INDEX IF EXISTS IX_Membership_Status_EndDate ON Membership;
CREATE INDEX IX_Membership_Status_EndDate
    ON Membership (status, end_date)
    INCLUDE (member_id, plan_id);

-- Payment: FK to Membership
DROP INDEX IF EXISTS IX_Payment_Membership ON Payment;
CREATE INDEX IX_Payment_Membership ON Payment (membership_id);

-- Report 3: revenue by month filters on payment_date and sums amount
DROP INDEX IF EXISTS IX_Payment_Date ON Payment;
CREATE INDEX IX_Payment_Date
    ON Payment (payment_date)
    INCLUDE (amount);

-- ClassSession: three FKs, plus the view and procedures filter on the date
DROP INDEX IF EXISTS IX_ClassSession_ClassType ON ClassSession;
CREATE INDEX IX_ClassSession_ClassType ON ClassSession (class_type_id);

DROP INDEX IF EXISTS IX_ClassSession_Trainer ON ClassSession;
CREATE INDEX IX_ClassSession_Trainer ON ClassSession (trainer_id);

DROP INDEX IF EXISTS IX_ClassSession_Room ON ClassSession;
CREATE INDEX IX_ClassSession_Room ON ClassSession (room_id);

DROP INDEX IF EXISTS IX_ClassSession_Time ON ClassSession;
CREATE INDEX IX_ClassSession_Time ON ClassSession (session_date_time);

-- Booking: usp_BookClass counts bookings per session; reports 4, 5, 6 join on it.
-- No separate index on member_id: UQ_Booking_MemberSession (member_id, session_id)
-- already starts with member_id, so it serves those lookups.
DROP INDEX IF EXISTS IX_Booking_Session ON Booking;
CREATE INDEX IX_Booking_Session
    ON Booking (session_id)
    INCLUDE (status, attended);

-- CheckIn: reports 7 and 9 (last visit / visits per member) - the index measured in Part A
DROP INDEX IF EXISTS IX_CheckIn_Member_Time ON CheckIn;
CREATE INDEX IX_CheckIn_Member_Time ON CheckIn (member_id, checkin_date_time);
GO

-- List every index in GymDB
SELECT t.name AS table_name,
       i.name AS index_name,
       i.type_desc,
       i.is_unique
FROM sys.indexes AS i
JOIN sys.tables  AS t ON t.object_id = i.object_id
WHERE i.name IS NOT NULL
ORDER BY t.name, i.name;
