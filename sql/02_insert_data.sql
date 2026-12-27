/* =========================================================
   PulseFit Gym Database - Step 4: sample data
   Run 01_create_tables.sql first (it gives you empty tables).
   All dates are relative to today, so the "awkward cases"
   stay true whenever you run this script.
   ========================================================= */

USE GymDB;
GO

-- Stop if the tables already have data (IDs below assume a fresh database)
IF EXISTS (SELECT 1 FROM Member)
    THROW 50000, 'GymDB already has data. Run 01_create_tables.sql first to start fresh.', 1;

DECLARE @today DATE = CAST(GETDATE() AS DATE);

/* ---------- 1. Lookup tables ---------- */

INSERT INTO [Plan] (name, monthly_price, class_limit_per_week) VALUES
    ('Basic',    25.00,  0),      -- plan_id 1: gym floor only, no classes (Rule 4)
    ('Standard', 45.00,  3),      -- plan_id 2
    ('Premium',  70.00, 10);      -- plan_id 3

INSERT INTO Trainer (first_name, last_name, specialty, hire_date, hourly_rate) VALUES
    ('Sofia',  'Alvarez', 'Yoga',     DATEADD(YEAR, -4, @today), 32.50),   -- trainer_id 1
    ('Marcus', 'Reed',    'Cycling',  DATEADD(YEAR, -2, @today), 30.00),   -- 2
    ('Aisha',  'Bello',   'HIIT',     DATEADD(YEAR, -3, @today), 35.00),   -- 3
    ('Tom',    'Fischer', 'Pilates',  DATEADD(MONTH, -8, @today), 28.00);  -- 4

INSERT INTO ClassType (name, length_in_minutes) VALUES
    ('Yoga', 60), ('Spin', 45), ('HIIT', 30), ('Pilates', 50);              -- class_type_id 1-4

INSERT INTO Room (name, capacity) VALUES
    ('Studio A',     20),     -- room_id 1
    ('Spin Room',    12),     -- room_id 2
    ('Small Studio',  6);     -- room_id 3

/* ---------- 2. Members (15) ---------- */
-- join_date = the start of their first membership

INSERT INTO Member (first_name, last_name, email, phone, date_of_birth, join_date) VALUES
    ('Amara',  'Okafor',  'amara.okafor@example.com',  '555-0101', '1990-03-12', DATEADD(DAY, -400, @today)), -- 1  expired + active plan
    ('Ben',    'Carter',  'ben.carter@example.com',    NULL,       '1985-07-24', DATEADD(DAY, -355, @today)), -- 2  no phone, Basic, ending soon
    ('Chloe',  'Nguyen',  'chloe.nguyen@example.com',  '555-0103', '1998-11-02', DATEADD(DAY, -300, @today)), -- 3  cancelled + active plan
    ('David',  'Mensah',  'david.mensah@example.com',  '555-0104', '1979-01-30', DATEADD(DAY, -200, @today)), -- 4
    ('Elena',  'Rossi',   'elena.rossi@example.com',   '555-0105', '1993-05-17', DATEADD(DAY, -360, @today)), -- 5  ending in 5 days
    ('Farid',  'Haddad',  'farid.haddad@example.com',  '555-0106', '2001-09-09', DATEADD(DAY, -150, @today)), -- 6
    ('Grace',  'Lee',     'grace.lee@example.com',     '555-0107', '1988-12-21', DATEADD(DAY, -120, @today)), -- 7
    ('Hassan', 'Ali',     'hassan.ali@example.com',    '555-0108', '1995-04-05', DATEADD(DAY, -100, @today)), -- 8
    ('Ines',   'Martin',  'ines.martin@example.com',   '555-0109', '1982-08-14', DATEADD(DAY, -250, @today)), -- 9  away 45 days
    ('Jamal',  'Brooks',  'jamal.brooks@example.com',  '555-0110', '1999-02-27', DATEADD(DAY,  -80, @today)), -- 10
    ('Kofi',   'Asante',  'kofi.asante@example.com',   '555-0111', '1991-06-11', DATEADD(DAY,  -60, @today)), -- 11
    ('Lina',   'Petrova', 'lina.petrova@example.com',  '555-0112', '1996-10-03', DATEADD(DAY,  -45, @today)), -- 12
    ('Marco',  'Silva',   'marco.silva@example.com',   '555-0113', '1987-03-19', DATEADD(DAY,  -30, @today)), -- 13
    ('Nadia',  'Hussein', 'nadia.hussein@example.com', '555-0114', '2004-01-08', DATEADD(DAY, -180, @today)), -- 14 away 60 days
    ('Omar',   'Reyes',   'omar.reyes@example.com',    '555-0115', '2000-07-29', DATEADD(DAY,  -20, @today)); -- 15 never booked, never visited

/* ---------- 3. Memberships ---------- */
-- Each member has exactly ONE Active membership (Rule 5)

INSERT INTO Membership (member_id, plan_id, start_date, end_date, status) VALUES
    (1,  2, DATEADD(DAY, -400, @today), DATEADD(DAY, -35, @today), 'Expired'),   -- membership_id 1
    (1,  3, DATEADD(DAY,  -34, @today), DATEADD(DAY, 331, @today), 'Active'),    -- 2
    (2,  1, DATEADD(DAY, -355, @today), DATEADD(DAY,  10, @today), 'Active'),    -- 3  ends in 10 days
    (3,  2, DATEADD(DAY, -300, @today), DATEADD(DAY, -200, @today), 'Cancelled'),-- 4
    (3,  2, DATEADD(DAY,  -90, @today), DATEADD(DAY, 275, @today), 'Active'),    -- 5
    (4,  3, DATEADD(DAY, -200, @today), DATEADD(DAY, 165, @today), 'Active'),    -- 6
    (5,  2, DATEADD(DAY, -360, @today), DATEADD(DAY,   5, @today), 'Active'),    -- 7  ends in 5 days
    (6,  3, DATEADD(DAY, -150, @today), DATEADD(DAY, 215, @today), 'Active'),    -- 8
    (7,  2, DATEADD(DAY, -120, @today), DATEADD(DAY, 245, @today), 'Active'),    -- 9
    (8,  2, DATEADD(DAY, -100, @today), DATEADD(DAY, 265, @today), 'Active'),    -- 10
    (9,  1, DATEADD(DAY, -250, @today), DATEADD(DAY, 115, @today), 'Active'),    -- 11
    (10, 3, DATEADD(DAY,  -80, @today), DATEADD(DAY, 285, @today), 'Active'),    -- 12
    (11, 2, DATEADD(DAY,  -60, @today), DATEADD(DAY, 305, @today), 'Active'),    -- 13
    (12, 2, DATEADD(DAY,  -45, @today), DATEADD(DAY, 320, @today), 'Active'),    -- 14
    (13, 3, DATEADD(DAY,  -30, @today), DATEADD(DAY, 335, @today), 'Active'),    -- 15
    (14, 1, DATEADD(DAY, -180, @today), DATEADD(DAY, 185, @today), 'Active'),    -- 16
    (15, 2, DATEADD(DAY,  -20, @today), DATEADD(DAY, 345, @today), 'Active');    -- 17

/* ---------- 4. Payments ---------- */
-- One payment per month of each membership, from its start date up to
-- today (or its end date). Built with a small list of numbers 0-13
-- instead of typing ~90 rows by hand.

WITH Months AS (
    SELECT n FROM (VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12),(13)) AS t(n)
)
INSERT INTO Payment (membership_id, amount, payment_date, payment_method)
SELECT ms.membership_id,
       p.monthly_price,
       DATEADD(MONTH, m.n, ms.start_date),
       CASE ms.membership_id % 3 WHEN 0 THEN 'Card' WHEN 1 THEN 'Bank transfer' ELSE 'Cash' END
FROM Membership AS ms
JOIN [Plan]     AS p ON p.plan_id = ms.plan_id
JOIN Months     AS m ON DATEADD(MONTH, m.n, ms.start_date) <= @today
                    AND DATEADD(MONTH, m.n, ms.start_date) <  ms.end_date;

/* ---------- 5. Class sessions: 6 past, 4 upcoming ---------- */

INSERT INTO ClassSession (class_type_id, trainer_id, room_id, session_date_time, capacity) VALUES
    (1, 1, 1, DATEADD(HOUR,  7, CAST(DATEADD(DAY, -14, @today) AS DATETIME2(0))), 15), -- 1  Yoga
    (2, 2, 2, DATEADD(HOUR, 18, CAST(DATEADD(DAY, -10, @today) AS DATETIME2(0))), 12), -- 2  Spin
    (3, 3, 3, DATEADD(HOUR, 18, CAST(DATEADD(DAY,  -7, @today) AS DATETIME2(0))),  4), -- 3  HIIT  FULL (past)
    (4, 4, 1, DATEADD(HOUR,  9, CAST(DATEADD(DAY,  -5, @today) AS DATETIME2(0))), 15), -- 4  Pilates
    (1, 1, 1, DATEADD(HOUR,  7, CAST(DATEADD(DAY,  -3, @today) AS DATETIME2(0))), 15), -- 5  Yoga
    (2, 2, 2, DATEADD(HOUR, 18, CAST(DATEADD(DAY,  -2, @today) AS DATETIME2(0))), 12), -- 6  Spin
    (3, 3, 3, DATEADD(HOUR, 18, CAST(DATEADD(DAY,   1, @today) AS DATETIME2(0))),  4), -- 7  HIIT  FULL (upcoming)
    (1, 1, 1, DATEADD(HOUR,  7, CAST(DATEADD(DAY,   2, @today) AS DATETIME2(0))), 15), -- 8  Yoga
    (2, 2, 2, DATEADD(HOUR, 18, CAST(DATEADD(DAY,   3, @today) AS DATETIME2(0))), 12), -- 9  Spin
    (4, 4, 1, DATEADD(HOUR,  9, CAST(DATEADD(DAY,   5, @today) AS DATETIME2(0))), 15); -- 10 Pilates

/* ---------- 6. Bookings ---------- */
-- Only members on Standard/Premium book (Rule 14).
-- Members 2, 9, 14 (Basic) and 15 (never booked) have no bookings.
-- attended: 1 = came, 0 = no-show, NULL = cancelled or not happened yet.
-- Booked 2 days before a past class; upcoming classes were booked an hour ago.

INSERT INTO Booking (member_id, session_id, booking_date_time, status, attended)
SELECT v.member_id, v.session_id,
       CASE WHEN cs.session_date_time < SYSDATETIME()
            THEN DATEADD(DAY, -2, cs.session_date_time)
            ELSE DATEADD(HOUR, -1, SYSDATETIME()) END,
       v.status, v.attended
FROM (VALUES
    -- session 1 (14 days ago)
    (1, 1, 'Booked', 1), (3, 1, 'Booked', 1), (4, 1, 'Booked', 1),
    (5, 1, 'Booked', 1), (6, 1, 'Booked', 1), (7, 1, 'Booked', 0),          -- Grace: no-show
    -- session 2 (10 days ago)
    (3, 2, 'Booked', 1), (8, 2, 'Booked', 1), (10, 2, 'Booked', 1),
    (11, 2, 'Booked', 1), (12, 2, 'Cancelled', NULL),                       -- Lina cancelled
    -- session 3 (7 days ago) - FULL: 4 bookings, capacity 4
    (4, 3, 'Booked', 1), (5, 3, 'Booked', 1), (6, 3, 'Booked', 1), (13, 3, 'Booked', 0), -- Marco: no-show
    -- session 4 (5 days ago)
    (1, 4, 'Booked', 1), (7, 4, 'Booked', 1), (8, 4, 'Booked', 1), (10, 4, 'Booked', 0), -- Jamal: no-show
    -- session 5 (3 days ago)
    (3, 5, 'Booked', 1), (11, 5, 'Booked', 1), (12, 5, 'Booked', 1), (4, 5, 'Cancelled', NULL),
    -- session 6 (2 days ago)
    (5, 6, 'Booked', 1), (6, 6, 'Booked', 1), (10, 6, 'Booked', 1),
    -- session 7 (tomorrow) - FULL
    (1, 7, 'Booked', NULL), (3, 7, 'Booked', NULL), (7, 7, 'Booked', NULL), (8, 7, 'Booked', NULL),
    -- session 8 (in 2 days)
    (11, 8, 'Booked', NULL), (12, 8, 'Booked', NULL), (13, 8, 'Cancelled', NULL),
    -- session 9 (in 3 days)
    (4, 9, 'Booked', NULL), (5, 9, 'Booked', NULL),
    -- session 10 (in 5 days)
    (6, 10, 'Booked', NULL), (10, 10, 'Booked', NULL), (1, 10, 'Booked', NULL)
) AS v(member_id, session_id, status, attended)
JOIN ClassSession AS cs ON cs.session_id = v.session_id;

/* ---------- 7. Check-ins ---------- */

-- Everyone who attended a class checked in 10 minutes before it started
INSERT INTO CheckIn (member_id, checkin_date_time)
SELECT b.member_id, DATEADD(MINUTE, -10, cs.session_date_time)
FROM Booking AS b
JOIN ClassSession AS cs ON cs.session_id = b.session_id
WHERE b.attended = 1;

-- Plus gym-floor visits (no class). Members 9 and 14 have not been in for 30+ days.
-- Member 15 has never checked in at all.
INSERT INTO CheckIn (member_id, checkin_date_time)
SELECT v.member_id, DATEADD(HOUR, v.hour_of_day, CAST(DATEADD(DAY, -v.days_ago, @today) AS DATETIME2(0)))
FROM (VALUES
    (1, 20, 17), (1, 25, 8),
    (2, 1, 6), (2, 3, 19), (2, 8, 7), (2, 15, 18),
    (3, 6, 12), (4, 4, 17), (5, 9, 8), (6, 1, 20), (7, 12, 6),
    (8, 2, 13), (9, 45, 18), (9, 52, 18), (10, 8, 19), (11, 11, 7),
    (12, 1, 16), (13, 4, 10), (14, 60, 9), (14, 75, 9)
) AS v(member_id, days_ago, hour_of_day);

/* ---------- 8. Row counts ---------- */
SELECT 'Member' AS table_name, COUNT(*) AS row_count FROM Member
UNION ALL SELECT 'Plan',         COUNT(*) FROM [Plan]
UNION ALL SELECT 'Membership',   COUNT(*) FROM Membership
UNION ALL SELECT 'Payment',      COUNT(*) FROM Payment
UNION ALL SELECT 'Trainer',      COUNT(*) FROM Trainer
UNION ALL SELECT 'ClassType',    COUNT(*) FROM ClassType
UNION ALL SELECT 'Room',         COUNT(*) FROM Room
UNION ALL SELECT 'ClassSession', COUNT(*) FROM ClassSession
UNION ALL SELECT 'Booking',      COUNT(*) FROM Booking
UNION ALL SELECT 'CheckIn',      COUNT(*) FROM CheckIn;
GO


/* =========================================================
   INSERTS THAT MUST FAIL - proof the constraints work.
   Highlight ONE and run it. Each should give the error shown.
   ========================================================= */
/*
-- Rule 3: too young (born 2014, joining today)
INSERT INTO Member (first_name, last_name, email, date_of_birth)
VALUES ('Too', 'Young', 'too.young@example.com', '2014-05-01');
-- Error: CHECK constraint "CK_Member_Age16"

-- Rule 2: duplicate email
INSERT INTO Member (first_name, last_name, email, date_of_birth)
VALUES ('Fake', 'Amara', 'amara.okafor@example.com', '1990-01-01');
-- Error: UNIQUE KEY constraint "UQ_Member_Email"

-- Rule 8: payment of zero or less
INSERT INTO Payment (membership_id, amount, payment_method) VALUES (2, -45.00, 'Card');
-- Error: CHECK constraint "CK_Payment_Amount"

-- Rule 7: payment method not allowed
INSERT INTO Payment (membership_id, amount, payment_method) VALUES (2, 45.00, 'Bitcoin');
-- Error: CHECK constraint "CK_Payment_Method"

-- Rule 7: payment for a membership that doesn't exist
INSERT INTO Payment (membership_id, amount, payment_method) VALUES (999, 45.00, 'Card');
-- Error: FOREIGN KEY constraint "FK_Payment_Membership"

-- Rule 6: membership status not allowed
INSERT INTO Membership (member_id, plan_id, start_date, end_date, status)
VALUES (15, 2, '2026-01-01', '2026-12-31', 'Paused');
-- Error: CHECK constraint "CK_Membership_Status"

-- Membership ending before it starts
INSERT INTO Membership (member_id, plan_id, start_date, end_date)
VALUES (15, 2, '2026-12-31', '2026-01-01');
-- Error: CHECK constraint "CK_Membership_Dates"

-- Rule 12: same member, same session, twice
INSERT INTO Booking (member_id, session_id) VALUES (1, 1);
-- Error: UNIQUE KEY constraint "UQ_Booking_MemberSession"

-- Rule 15: booking status not allowed
INSERT INTO Booking (member_id, session_id, status) VALUES (15, 8, 'Waiting');
-- Error: CHECK constraint "CK_Booking_Status"

-- Booking for a member who doesn't exist
INSERT INTO Booking (member_id, session_id) VALUES (999, 8);
-- Error: FOREIGN KEY constraint "FK_Booking_Member"

-- Duplicate plan name
INSERT INTO [Plan] (name, monthly_price, class_limit_per_week) VALUES ('Basic', 20.00, 0);
-- Error: UNIQUE KEY constraint "UQ_Plan_Name"

-- Room with no space
INSERT INTO Room (name, capacity) VALUES ('Broom Cupboard', 0);
-- Error: CHECK constraint "CK_Room_Capacity"
*/
