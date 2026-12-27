/* =========================================================
   PulseFit Gym Database - Step 5: business reports
   Run 01_create_tables.sql and 02_insert_data.sql first.
   ========================================================= */

USE GymDB;
GO

/* ---------------------------------------------------------
   1. Every member with their current active plan and end date
   --------------------------------------------------------- */
SELECT mb.member_id,
       mb.first_name + ' ' + mb.last_name AS member_name,
       p.name      AS plan_name,
       ms.end_date
FROM Member     AS mb
JOIN Membership AS ms ON ms.member_id = mb.member_id
JOIN [Plan]     AS p  ON p.plan_id    = ms.plan_id
WHERE ms.status = 'Active'
ORDER BY mb.member_id;


/* ---------------------------------------------------------
   2. Memberships ending in the next 14 days
   --------------------------------------------------------- */
select mb.member_id,
       mb.first_name + ' ' + mb.last_name AS member_name,
       p.name      AS plan_name,
       ms.end_date
from Member     as mb
join Membership as ms on ms.member_id = mb.member_id
join [Plan]     as p  on p.plan_id    = ms.plan_id
where ms.status = 'Active'
and ms.end_date between CAST(GETDATE() AS DATE) and DATEADD(DAY, 14, CAST(GETDATE() AS DATE))  -- compare dates to dates
order by ms.end_date asc;


/* ---------------------------------------------------------
   3. Revenue per month, last 6 full months
   Revenue = money received, so it comes from Payment.
   --------------------------------------------------------- */
SELECT YEAR(payment_date)  AS [year],
       MONTH(payment_date) AS [month],
       SUM(amount)         AS total_revenue
FROM Payment
WHERE payment_date >= DATEADD(MONTH, -5, DATEFROMPARTS(YEAR(GETDATE()), MONTH(GETDATE()), 1))
GROUP BY YEAR(payment_date), MONTH(payment_date)
ORDER BY [year], [month];


/* ---------------------------------------------------------
   4. Class types ranked by number of bookings (not cancelled)
   --------------------------------------------------------- */
select ct.class_type_id,
       ct.name as class_type_name,
       count(b.booking_id) as total_bookings
from ClassType as ct
join ClassSession as cs on cs.class_type_id = ct.class_type_id
join Booking as b on b.session_id = cs.session_id
where b.status = 'Booked'
group by ct.class_type_id, ct.name
order by total_bookings desc;


/* ---------------------------------------------------------
   5. Fill rate of each session
   LEFT JOIN keeps empty sessions (0%); the status filter is in
   the ON clause so it doesn't turn the LEFT JOIN into an inner join.
   --------------------------------------------------------- */
SELECT cs.session_id,
       ct.name     AS class_type_name,
       cs.capacity,
       COUNT(b.booking_id) AS booked,
       CAST(COUNT(b.booking_id) * 100.0 / cs.capacity AS DECIMAL(5,1)) AS fill_rate_percentage
FROM ClassSession AS cs
JOIN ClassType    AS ct ON ct.class_type_id = cs.class_type_id
LEFT JOIN Booking AS b  ON b.session_id = cs.session_id
                       AND b.status = 'Booked'
GROUP BY cs.session_id, ct.name, cs.capacity
ORDER BY fill_rate_percentage DESC;


/* ---------------------------------------------------------
   6. Each trainer's sessions taught and average attendance
   Two steps: count per session first (CTE), then average per
   trainer. Joining bookings first would multiply the rows.
   --------------------------------------------------------- */
WITH SessionAttendance AS (
    SELECT cs.session_id,
           cs.trainer_id,
           COUNT(CASE WHEN b.attended = 1 THEN 1 END) AS attended_count
    FROM ClassSession AS cs
    LEFT JOIN Booking AS b ON b.session_id = cs.session_id
    WHERE cs.session_date_time < SYSDATETIME()       -- past sessions only
    GROUP BY cs.session_id, cs.trainer_id
)
SELECT t.trainer_id,
       t.first_name + ' ' + t.last_name AS trainer_name,
       COUNT(sa.session_id)              AS sessions_taught,
       CAST(AVG(sa.attended_count * 1.0) AS DECIMAL(4,1)) AS average_attendance
FROM Trainer AS t
LEFT JOIN SessionAttendance AS sa ON sa.trainer_id = t.trainer_id
GROUP BY t.trainer_id, t.first_name, t.last_name
ORDER BY sessions_taught DESC, average_attendance DESC;


/* ---------------------------------------------------------
   7. Members who haven't checked in for 30+ days
   LEFT JOIN keeps members with NO check-ins at all (Omar),
   whose MAX() is NULL, so the HAVING tests for that too.
   --------------------------------------------------------- */
SELECT mb.member_id,
       mb.first_name + ' ' + mb.last_name               AS member_name,
       MAX(c.checkin_date_time)                         AS last_checkin,
       DATEDIFF(DAY, MAX(c.checkin_date_time), SYSDATETIME()) AS days_away
FROM Member AS mb
LEFT JOIN CheckIn AS c ON c.member_id = mb.member_id
GROUP BY mb.member_id, mb.first_name, mb.last_name
HAVING MAX(c.checkin_date_time) IS NULL                               -- never visited
    OR MAX(c.checkin_date_time) < DATEADD(DAY, -30, SYSDATETIME())    -- last visit 30+ days ago
ORDER BY last_checkin;                                                -- NULLs (never) first


/* ---------------------------------------------------------
   8. No-show rate per member
   Counts only bookings that were kept (not cancelled) and whose
   class has happened (attended is 1 or 0, not NULL).
   --------------------------------------------------------- */
SELECT mb.member_id,
       mb.first_name + ' ' + mb.last_name AS member_name,
       COUNT(*)                                       AS classes_due,
       SUM(CASE WHEN b.attended = 0 THEN 1 ELSE 0 END) AS no_shows,
       CAST(SUM(CASE WHEN b.attended = 0 THEN 1 ELSE 0 END) * 100.0 / COUNT(*)
            AS DECIMAL(5,1))                          AS no_show_rate_pct
FROM Member  AS mb
JOIN Booking AS b ON b.member_id = mb.member_id
WHERE b.status = 'Booked'
  AND b.attended IS NOT NULL
GROUP BY mb.member_id, mb.first_name, mb.last_name
ORDER BY no_show_rate_pct DESC, member_name;


/* ---------------------------------------------------------
   9. Each member's visits per month, ranked within that month
   Step 1 (CTE): visits per member per month.
   Step 2: RANK() restarts for each month (PARTITION BY).
   --------------------------------------------------------- */
WITH MonthlyVisits AS (
    SELECT member_id,
           DATEFROMPARTS(YEAR(checkin_date_time), MONTH(checkin_date_time), 1) AS visit_month,
           COUNT(*) AS visits
    FROM CheckIn
    GROUP BY member_id,
             DATEFROMPARTS(YEAR(checkin_date_time), MONTH(checkin_date_time), 1)
)
SELECT FORMAT(mv.visit_month, 'yyyy-MM')   AS visit_month,
       mb.first_name + ' ' + mb.last_name  AS member_name,
       mv.visits,
       RANK() OVER (PARTITION BY mv.visit_month ORDER BY mv.visits DESC) AS rank_in_month
FROM MonthlyVisits AS mv
JOIN Member        AS mb ON mb.member_id = mv.member_id
ORDER BY mv.visit_month DESC, rank_in_month, member_name;


/* ---------------------------------------------------------
   10. Members who have never booked a class
   NOT EXISTS: keep the member if no booking row exists for them.
   Plan name shows WHY: Basic members can't book; Omar could.
   --------------------------------------------------------- */
SELECT mb.member_id,
       mb.first_name + ' ' + mb.last_name AS member_name,
       p.name AS plan_name
FROM Member     AS mb
JOIN Membership AS ms ON ms.member_id = mb.member_id AND ms.status = 'Active'
JOIN [Plan]     AS p  ON p.plan_id    = ms.plan_id
WHERE NOT EXISTS (SELECT 1
                  FROM Booking AS b
                  WHERE b.member_id = mb.member_id)
ORDER BY mb.member_id;
