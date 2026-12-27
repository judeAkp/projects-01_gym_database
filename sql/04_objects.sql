/* =========================================================
   PulseFit Gym Database - Step 6: views, functions,
   procedures and triggers (the business logic)
   Run after 01_create_tables.sql and 02_insert_data.sql.
   Re-runnable: CREATE OR ALTER replaces existing objects.
   ========================================================= */

USE GymDB;
GO
SET ANSI_NULLS ON;           -- required for filtered indexes (section 1)
SET QUOTED_IDENTIFIER ON;
GO

/* =========================================================
   1. Rule 5: only ONE active membership per member
   A filtered unique index: email-style uniqueness, but only
   for rows WHERE status = 'Active'. Expired/Cancelled rows
   can repeat as often as they like.
   ========================================================= */
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_Membership_OneActive')
    CREATE UNIQUE INDEX UX_Membership_OneActive
        ON Membership (member_id)
        WHERE status = 'Active';
GO

/* =========================================================
   2. Audit table for the membership trigger (section 8)
   ========================================================= */
IF OBJECT_ID('MembershipStatusLog') IS NULL
    CREATE TABLE MembershipStatusLog (
        log_id         INT IDENTITY(1,1) PRIMARY KEY,
        membership_id  INT          NOT NULL,
        old_status     VARCHAR(10)  NOT NULL,
        new_status     VARCHAR(10)  NOT NULL,
        changed_at     DATETIME2(0) NOT NULL CONSTRAINT DF_Log_ChangedAt DEFAULT SYSDATETIME(),
        changed_by     NVARCHAR(128) NOT NULL CONSTRAINT DF_Log_ChangedBy DEFAULT SUSER_SNAME()
    );
GO

/* =========================================================
   3. VIEW: upcoming sessions with seats left
   ========================================================= */
CREATE OR ALTER VIEW vw_UpcomingSchedule
AS
SELECT cs.session_id,
       ct.name                            AS class_name,
       t.first_name + ' ' + t.last_name   AS trainer_name,
       r.name                             AS room_name,
       cs.session_date_time,
       cs.capacity,
       cs.capacity - COUNT(b.booking_id)  AS seats_left
FROM ClassSession AS cs
JOIN ClassType    AS ct ON ct.class_type_id = cs.class_type_id
JOIN Trainer      AS t  ON t.trainer_id     = cs.trainer_id
JOIN Room         AS r  ON r.room_id        = cs.room_id
LEFT JOIN Booking AS b  ON b.session_id = cs.session_id
                       AND b.status = 'Booked'
WHERE cs.session_date_time > SYSDATETIME()
GROUP BY cs.session_id, ct.name, t.first_name, t.last_name, r.name,
         cs.session_date_time, cs.capacity;
GO

/* =========================================================
   4. FUNCTION: a member's active plan (inline table-valued)
   Returns one row, or no rows if they have no active plan.
   ========================================================= */
CREATE OR ALTER FUNCTION dbo.fn_ActivePlan (@MemberID INT)
RETURNS TABLE
AS
RETURN
    SELECT ms.membership_id,
           p.plan_id,
           p.name AS plan_name,
           p.class_limit_per_week,
           ms.start_date,
           ms.end_date
    FROM Membership AS ms
    JOIN [Plan]     AS p ON p.plan_id = ms.plan_id
    WHERE ms.member_id = @MemberID
      AND ms.status    = 'Active'
      AND CAST(GETDATE() AS DATE) BETWEEN ms.start_date AND ms.end_date;
GO

/* =========================================================
   5. PROCEDURE: cancel a booking (Rule 15)
   Updates the status instead of deleting, so history is kept.
   ========================================================= */
CREATE OR ALTER PROCEDURE usp_CancelBooking
    @BookingID INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Status VARCHAR(10), @SessionTime DATETIME2(0);

    SELECT @Status = b.status, @SessionTime = cs.session_date_time
    FROM Booking AS b
    JOIN ClassSession AS cs ON cs.session_id = b.session_id
    WHERE b.booking_id = @BookingID;

    IF @Status IS NULL
        THROW 50010, 'Booking not found.', 1;
    IF @Status = 'Cancelled'
        THROW 50011, 'This booking is already cancelled.', 1;
    IF @SessionTime <= SYSDATETIME()
        THROW 50012, 'This class has already started and cannot be cancelled.', 1;

    UPDATE Booking
    SET status = 'Cancelled'
    WHERE booking_id = @BookingID;
END
GO

/* =========================================================
   6. PROCEDURE: book a class (Rules 12, 13, 14 + weekly limit)
   Checks every rule; if one fails, THROW stops with a clear
   message and nothing is saved.
   ========================================================= */
CREATE OR ALTER PROCEDURE usp_BookClass
    @MemberID  INT,
    @SessionID INT,
    @BookingID INT = NULL OUTPUT          -- hands the new booking's ID back
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;                    -- any error rolls the transaction back

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @SessionTime DATETIME2(0), @Capacity INT, @ClassLimit INT,
                @ExistingStatus VARCHAR(10), @WeekStart DATE;

        IF NOT EXISTS (SELECT 1 FROM Member WHERE member_id = @MemberID)
            THROW 50001, 'Member not found.', 1;

        -- UPDLOCK, HOLDLOCK locks this session row until COMMIT, so two people
        -- booking at the same moment can't both take the last seat.
        SELECT @SessionTime = session_date_time, @Capacity = capacity
        FROM ClassSession WITH (UPDLOCK, HOLDLOCK)
        WHERE session_id = @SessionID;

        IF @SessionTime IS NULL
            THROW 50002, 'Session not found.', 1;
        IF @SessionTime <= SYSDATETIME()
            THROW 50003, 'This session has already started.', 1;

        -- Rule 14: an active plan that includes classes
        SELECT @ClassLimit = class_limit_per_week FROM dbo.fn_ActivePlan(@MemberID);

        IF @ClassLimit IS NULL
            THROW 50004, 'Member has no active plan.', 1;
        IF @ClassLimit = 0
            THROW 50005, 'Member''s plan does not include classes.', 1;

        -- Rule 12: not already booked
        SELECT @ExistingStatus = status
        FROM Booking
        WHERE member_id = @MemberID AND session_id = @SessionID;

        IF @ExistingStatus = 'Booked'
            THROW 50006, 'Member has already booked this session.', 1;

        -- Rule 13: not full
        IF (SELECT COUNT(*) FROM Booking
            WHERE session_id = @SessionID AND status = 'Booked') >= @Capacity
            THROW 50007, 'Session is full.', 1;

        -- Rule 4: weekly class limit (Monday-to-Sunday week of the session)
        SET @WeekStart = DATEADD(DAY,
                                 -((DATEPART(WEEKDAY, @SessionTime) + @@DATEFIRST - 2) % 7),
                                 CAST(@SessionTime AS DATE));

        IF (SELECT COUNT(*)
            FROM Booking AS b
            JOIN ClassSession AS cs ON cs.session_id = b.session_id
            WHERE b.member_id = @MemberID
              AND b.status    = 'Booked'
              AND cs.session_date_time >= @WeekStart
              AND cs.session_date_time <  DATEADD(DAY, 7, @WeekStart)) >= @ClassLimit
            THROW 50008, 'Member has reached their weekly class limit.', 1;

        -- All checks passed: book it
        IF @ExistingStatus = 'Cancelled'
        BEGIN
            -- They cancelled earlier and are re-booking. The UNIQUE constraint
            -- (Rule 12) blocks a second row, so reuse the old one.
            UPDATE Booking
            SET status = 'Booked', booking_date_time = SYSDATETIME(), attended = NULL
            WHERE member_id = @MemberID AND session_id = @SessionID;

            SELECT @BookingID = booking_id
            FROM Booking
            WHERE member_id = @MemberID AND session_id = @SessionID;
        END
        ELSE
        BEGIN
            INSERT INTO Booking (member_id, session_id)
            VALUES (@MemberID, @SessionID);

            SET @BookingID = SCOPE_IDENTITY();
        END

        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;                            -- pass the original error to the caller
    END CATCH
END
GO

/* =========================================================
   7. PROCEDURE: add a new member with their first
   membership and first payment - all three, or none.
   ========================================================= */
CREATE OR ALTER PROCEDURE usp_AddMember
    @FirstName     VARCHAR(50),
    @LastName      VARCHAR(50),
    @Email         VARCHAR(100),
    @DateOfBirth   DATE,
    @PlanID        INT,
    @PaymentMethod VARCHAR(20),
    @Phone         VARCHAR(20) = NULL,
    @NewMemberID   INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Today DATE = CAST(GETDATE() AS DATE), @MembershipID INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM [Plan] WHERE plan_id = @PlanID)
            THROW 50020, 'Plan not found.', 1;

        -- 1 of 3: the member (constraints check email and age)
        INSERT INTO Member (first_name, last_name, email, phone, date_of_birth, join_date)
        VALUES (@FirstName, @LastName, @Email, @Phone, @DateOfBirth, @Today);
        SET @NewMemberID = SCOPE_IDENTITY();

        -- 2 of 3: a one-year membership starting today
        INSERT INTO Membership (member_id, plan_id, start_date, end_date, status)
        VALUES (@NewMemberID, @PlanID, @Today, DATEADD(YEAR, 1, @Today), 'Active');
        SET @MembershipID = SCOPE_IDENTITY();

        -- 3 of 3: the first month's payment
        INSERT INTO Payment (membership_id, amount, payment_date, payment_method)
        SELECT @MembershipID, monthly_price, @Today, @PaymentMethod
        FROM [Plan]
        WHERE plan_id = @PlanID;

        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;     -- undo the member AND the membership
        SET @NewMemberID = NULL;
        THROW;
    END CATCH
END
GO

/* =========================================================
   8. TRIGGER: log every membership status change
   'inserted' holds the new rows, 'deleted' the old ones.
   Written for many rows at once (an UPDATE can change several).
   ========================================================= */
CREATE OR ALTER TRIGGER trg_Membership_StatusAudit
ON Membership
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO MembershipStatusLog (membership_id, old_status, new_status)
    SELECT d.membership_id, d.status, i.status
    FROM inserted AS i
    JOIN deleted  AS d ON d.membership_id = i.membership_id
    WHERE i.status <> d.status;          -- only real changes
END
GO

/* =========================================================
   9. TRIGGER: Rule 11 - a session can't hold more people
   than its room. A CHECK can't look at another table; a
   trigger can.
   ========================================================= */
CREATE OR ALTER TRIGGER trg_ClassSession_RoomCapacity
ON ClassSession
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1
               FROM inserted AS i
               JOIN Room     AS r ON r.room_id = i.room_id
               WHERE i.capacity > r.capacity)
        THROW 50030, 'Session capacity cannot be more than the room capacity.', 1;
END
GO


/* =========================================================
   TESTS - highlight one block at a time and run it.
   These CHANGE data. To reset afterwards, run 01, 02, then
   this file again.
   ========================================================= */
/*
-- View: 4 upcoming sessions, tomorrow's HIIT has 0 seats left
SELECT * FROM vw_UpcomingSchedule ORDER BY session_date_time;

-- Function: Amara's active plan (Premium) / Omar's (Standard)
SELECT * FROM dbo.fn_ActivePlan(1);
SELECT * FROM dbo.fn_ActivePlan(15);

-- Book: Omar into session 8 - works, shows his new booking_id
DECLARE @id INT;
EXEC usp_BookClass @MemberID = 15, @SessionID = 8, @BookingID = @id OUTPUT;
SELECT @id AS new_booking_id;

-- Each of these must FAIL with the message shown
EXEC usp_BookClass @MemberID = 15, @SessionID = 8;    -- already booked this session
EXEC usp_BookClass @MemberID = 15, @SessionID = 7;    -- Session is full
EXEC usp_BookClass @MemberID = 2,  @SessionID = 9;    -- plan does not include classes (Basic)
EXEC usp_BookClass @MemberID = 15, @SessionID = 1;    -- session has already started
EXEC usp_BookClass @MemberID = 99, @SessionID = 9;    -- Member not found

-- Weekly limit: 4 sessions on the same day next week; Omar (Standard = 3/week)
INSERT INTO ClassSession (class_type_id, trainer_id, room_id, session_date_time, capacity)
SELECT 1, 1, 1, DATEADD(HOUR, h, CAST(DATEADD(DAY, 8, CAST(GETDATE() AS DATE)) AS DATETIME2(0))), 10
FROM (VALUES (7), (9), (12), (18)) AS t(h);
DECLARE @s INT = (SELECT MIN(session_id) FROM ClassSession WHERE session_date_time >= DATEADD(DAY, 8, CAST(GETDATE() AS DATE)));
EXEC usp_BookClass 15, @s;          -- 1 ok
SET @s += 1; EXEC usp_BookClass 15, @s;   -- 2 ok
SET @s += 1; EXEC usp_BookClass 15, @s;   -- 3 ok
SET @s += 1; EXEC usp_BookClass 15, @s;   -- 4: weekly class limit

-- Cancel, then cancel again
DECLARE @b INT = (SELECT booking_id FROM Booking WHERE member_id = 15 AND session_id = 8);
EXEC usp_CancelBooking @b;          -- works
EXEC usp_CancelBooking @b;          -- already cancelled
EXEC usp_BookClass 15, 8;           -- re-booking a cancelled booking works

-- Add member: works
DECLARE @m INT;
EXEC usp_AddMember 'Priya', 'Shah', 'priya.shah@example.com', '1994-02-14', 2, 'Card', @NewMemberID = @m OUTPUT;
SELECT * FROM Member WHERE member_id = @m;

-- Add member with a bad payment method: FAILS, and no member row is left behind
EXEC usp_AddMember 'Leo', 'Grant', 'leo.grant@example.com', '1990-01-01', 2, 'Bitcoin';
SELECT * FROM Member WHERE email = 'leo.grant@example.com';   -- 0 rows: rolled back

-- Rule 5: a second active membership is refused by UX_Membership_OneActive
INSERT INTO Membership (member_id, plan_id, start_date, end_date) VALUES (1, 2, GETDATE(), DATEADD(YEAR, 1, GETDATE()));

-- Rule 11: a 30-person session in a 6-person room is refused
INSERT INTO ClassSession (class_type_id, trainer_id, room_id, session_date_time, capacity)
VALUES (3, 3, 3, DATEADD(DAY, 10, GETDATE()), 30);

-- Audit trigger: expire Elena's membership, then read the log
UPDATE Membership SET status = 'Expired' WHERE membership_id = 7;
SELECT * FROM MembershipStatusLog;
*/
