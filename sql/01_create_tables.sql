/* =========================================================
   PulseFit Gym Database - Step 3: create the tables
   Re-runnable: drops and recreates GymDB each time.
   Rule numbers refer to PROJECT_BRIEF.md
   ========================================================= */

USE master;
GO
IF DB_ID('GymDB') IS NOT NULL
BEGIN
    ALTER DATABASE GymDB SET SINGLE_USER WITH ROLLBACK IMMEDIATE;  -- close open connections
    DROP DATABASE GymDB;
END
GO
CREATE DATABASE GymDB;
GO
USE GymDB;
GO

/* ---------- Tables with no foreign keys first ---------- */

CREATE TABLE Member (
    member_id      INT IDENTITY(1,1) PRIMARY KEY,
    first_name     VARCHAR(50)  NOT NULL,
    last_name      VARCHAR(50)  NOT NULL,
    email          VARCHAR(100) NOT NULL,
    phone          VARCHAR(20)  NULL,                                                -- Rule 1: optional
    date_of_birth  DATE         NOT NULL,
    join_date      DATE         NOT NULL CONSTRAINT DF_Member_JoinDate DEFAULT CAST(GETDATE() AS DATE),

    CONSTRAINT UQ_Member_Email UNIQUE (email),                                       -- Rule 2
    CONSTRAINT CK_Member_Age16 CHECK (join_date >= DATEADD(YEAR, 16, date_of_birth)) -- Rule 3
);
GO

CREATE TABLE [Plan] (                    -- PLAN is a reserved word, so it needs [brackets]
    plan_id               INT IDENTITY(1,1) PRIMARY KEY,
    name                  VARCHAR(50)  NOT NULL,
    monthly_price         DECIMAL(8,2) NOT NULL,
    class_limit_per_week  INT          NOT NULL,                                     -- Rule 4: 0 = no classes

    CONSTRAINT UQ_Plan_Name       UNIQUE (name),
    CONSTRAINT CK_Plan_Price      CHECK (monthly_price > 0),
    CONSTRAINT CK_Plan_ClassLimit CHECK (class_limit_per_week >= 0)
);
GO

CREATE TABLE Trainer (
    trainer_id   INT IDENTITY(1,1) PRIMARY KEY,
    first_name   VARCHAR(50)  NOT NULL,
    last_name    VARCHAR(50)  NOT NULL,
    specialty    VARCHAR(50)  NULL,
    hire_date    DATE         NOT NULL,
    hourly_rate  DECIMAL(6,2) NOT NULL,                                              -- Rule 9

    CONSTRAINT CK_Trainer_Rate CHECK (hourly_rate > 0)
);
GO

CREATE TABLE ClassType (
    class_type_id      INT IDENTITY(1,1) PRIMARY KEY,
    name               VARCHAR(50) NOT NULL,
    length_in_minutes  INT         NOT NULL,                                         -- Rule 10

    CONSTRAINT UQ_ClassType_Name   UNIQUE (name),
    CONSTRAINT CK_ClassType_Length CHECK (length_in_minutes > 0)
);
GO

CREATE TABLE Room (
    room_id   INT IDENTITY(1,1) PRIMARY KEY,
    name      VARCHAR(50) NOT NULL,
    capacity  INT         NOT NULL,                                                  -- Rule 11

    CONSTRAINT UQ_Room_Name     UNIQUE (name),
    CONSTRAINT CK_Room_Capacity CHECK (capacity > 0)
);
GO

/* ---------- Tables that point to the ones above ---------- */

CREATE TABLE Membership (
    membership_id  INT IDENTITY(1,1) PRIMARY KEY,
    member_id      INT         NOT NULL,
    plan_id        INT         NOT NULL,
    start_date     DATE        NOT NULL,
    end_date       DATE        NOT NULL,
    status         VARCHAR(10) NOT NULL CONSTRAINT DF_Membership_Status DEFAULT 'Active',

    CONSTRAINT FK_Membership_Member FOREIGN KEY (member_id) REFERENCES Member(member_id),  -- Rule 5
    CONSTRAINT FK_Membership_Plan   FOREIGN KEY (plan_id)   REFERENCES [Plan](plan_id),
    CONSTRAINT CK_Membership_Status CHECK (status IN ('Active', 'Expired', 'Cancelled')),  -- Rule 6
    CONSTRAINT CK_Membership_Dates  CHECK (end_date > start_date)
    -- Rule 5 "only one active at a time" compares rows, so it is enforced in Step 6
);
GO

CREATE TABLE Payment (
    payment_id      INT IDENTITY(1,1) PRIMARY KEY,
    membership_id   INT          NOT NULL,
    amount          DECIMAL(8,2) NOT NULL,
    payment_date    DATE         NOT NULL CONSTRAINT DF_Payment_Date DEFAULT CAST(GETDATE() AS DATE),
    payment_method  VARCHAR(20)  NOT NULL,

    CONSTRAINT FK_Payment_Membership FOREIGN KEY (membership_id) REFERENCES Membership(membership_id), -- Rule 7
    CONSTRAINT CK_Payment_Amount CHECK (amount > 0),                                                 -- Rule 8
    CONSTRAINT CK_Payment_Method CHECK (payment_method IN ('Card', 'Cash', 'Bank transfer'))         -- Rule 7
);
GO

CREATE TABLE ClassSession (
    session_id         INT IDENTITY(1,1) PRIMARY KEY,
    class_type_id      INT       NOT NULL,
    trainer_id         INT       NOT NULL,
    room_id            INT       NOT NULL,
    session_date_time  DATETIME2(0) NOT NULL,
    capacity           INT       NOT NULL,

    CONSTRAINT FK_ClassSession_ClassType FOREIGN KEY (class_type_id) REFERENCES ClassType(class_type_id), -- Rule 11
    CONSTRAINT FK_ClassSession_Trainer   FOREIGN KEY (trainer_id)    REFERENCES Trainer(trainer_id),
    CONSTRAINT FK_ClassSession_Room      FOREIGN KEY (room_id)       REFERENCES Room(room_id),
    CONSTRAINT CK_ClassSession_Capacity  CHECK (capacity > 0)
    -- Rule 11 "capacity <= room capacity" compares two tables, so it is enforced in Step 6
);
GO

CREATE TABLE Booking (
    booking_id         INT IDENTITY(1,1) PRIMARY KEY,
    member_id          INT          NOT NULL,
    session_id         INT          NOT NULL,
    booking_date_time  DATETIME2(0) NOT NULL CONSTRAINT DF_Booking_Time   DEFAULT SYSDATETIME(),
    status             VARCHAR(10)  NOT NULL CONSTRAINT DF_Booking_Status DEFAULT 'Booked',
    attended           BIT          NULL,                                    -- Rule 15: NULL = not yet recorded

    CONSTRAINT FK_Booking_Member  FOREIGN KEY (member_id)  REFERENCES Member(member_id),
    CONSTRAINT FK_Booking_Session FOREIGN KEY (session_id) REFERENCES ClassSession(session_id),
    CONSTRAINT UQ_Booking_MemberSession UNIQUE (member_id, session_id),     -- Rule 12
    CONSTRAINT CK_Booking_Status CHECK (status IN ('Booked', 'Cancelled'))  -- Rule 15
    -- Rules 13 and 14 (capacity, active plan) are checked in usp_BookClass in Step 6
);
GO

CREATE TABLE CheckIn (
    checkin_id         INT IDENTITY(1,1) PRIMARY KEY,
    member_id          INT          NOT NULL,
    checkin_date_time  DATETIME2(0) NOT NULL CONSTRAINT DF_CheckIn_Time DEFAULT SYSDATETIME(),  -- Rule 16

    CONSTRAINT FK_CheckIn_Member FOREIGN KEY (member_id) REFERENCES Member(member_id)
);
GO

/* ---------- Quick check: list the tables just created ---------- */
SELECT name AS table_name FROM sys.tables ORDER BY name;
