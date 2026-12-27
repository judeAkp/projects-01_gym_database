# Step 1 — Entities and Relationships (corrected)

## Entities and attributes

1. **Member**
   - member_id (PK), first_name, last_name, email (unique), phone (optional), date_of_birth, join_date
2. **Plan**
   - plan_id (PK), name, monthly_price, class_limit_per_week (0 = no classes)
3. **Membership**
   - membership_id (PK), member_id (FK), plan_id (FK), start_date, end_date, status (Active / Expired / Cancelled, enforced with a CHECK)
4. **Payment**
   - payment_id (PK), membership_id (FK), amount (> 0), payment_date, payment_method (Card / Cash / Bank transfer)
   - *No member_id: the member is found by joining through Membership.*
5. **Trainer**
   - trainer_id (PK), first_name, last_name, specialty, hire_date, hourly_rate
6. **ClassType**
   - class_type_id (PK), name, length_in_minutes
7. **Room**
   - room_id (PK), name, capacity
8. **ClassSession**
   - session_id (PK), class_type_id (FK), trainer_id (FK), room_id (FK), session_date_time, capacity
9. **Booking** *(bridge table between Member and ClassSession)*
   - booking_id (PK), member_id (FK), session_id (FK), booking_date_time, status (Booked / Cancelled), attended (NULL = not yet recorded, 1 = attended, 0 = no-show)
   - UNIQUE (member_id, session_id)
10. **CheckIn**
    - checkin_id (PK), member_id (FK), checkin_date_time

## Relationships

| One | Many | Through |
|---|---|---|
| Member | Membership | membership.member_id |
| Plan | Membership | membership.plan_id |
| Membership | Payment | payment.membership_id |
| Member | Booking | booking.member_id |
| ClassSession | Booking | booking.session_id |
| Member | CheckIn | checkin.member_id |
| ClassType | ClassSession | classsession.class_type_id |
| Trainer | ClassSession | classsession.trainer_id |
| Room | ClassSession | classsession.room_id |

**Many-to-many:** Member ↔ ClassSession, resolved by the **Booking** bridge table.

## How each rule will be enforced

| Rule | How | Step |
|---|---|---|
| 1, 4, 6–10, 16 | Columns and data types | 3 |
| 2: unique email | UNIQUE on member.email | 3 |
| 3: age 16+ at join | CHECK on date_of_birth vs join_date | 3 |
| 6: membership status values | CHECK status IN ('Active','Expired','Cancelled') | 3 |
| 7: payment methods | CHECK payment_method IN ('Card','Cash','Bank transfer') | 3 |
| 8: amount > 0 | CHECK amount > 0 | 3 |
| 12: no double booking | UNIQUE (member_id, session_id) on Booking | 3 |
| 15: cancel, record attendance | status and attended columns on Booking | 3 |
| 5: one active membership | Procedure check | 6 |
| 11: session capacity ≤ room capacity | Procedure check (or trigger) | 6 |
| 13: session not over capacity | Check in usp_BookClass | 6 |
| 14: active plan that includes classes | Check in usp_BookClass | 6 |

## Removed, and why

- **member_id on Payment:** duplicated a fact Membership already holds, so the two could disagree.
- **Membership → Booking link:** not required by any rule. Rule 14 is checked by a procedure.
- **MembershipStatus table:** replaced by a CHECK constraint, which is simpler for 3 fixed values.
- **Visitor:** not in the requirements (scope creep). Saved as a "Future improvement" for the README.
