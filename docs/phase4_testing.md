# Phase 4 – Security, Transactions & Test Evidence

## Roles
| Feature | HR_ADMIN | EMPLOYEE |
|---|---:|---:|
| List/create employees | Yes | No |
| View all attendance | Yes | No |
| View own attendance | Yes | Yes |
| View all payroll | Yes | No |
| View own payroll | Yes | Yes |
| Generate monthly payroll | Yes | No |
| View reports | Yes | No |

The API derives the employee identity from the authenticated session, never from a client-supplied employee ID for employee self-service.

## Transaction safety
The payroll generation endpoint begins a transaction, calls the stored procedure, commits on success and rolls back on error. The stored procedure also has an exception handler that rolls back its own work and rethrows the error.

## Test cases
| ID | Test | Expected result |
|---|---|---|
| T01 | HR login with valid credentials | Login succeeds |
| T02 | Invalid password | 401; no session created |
| T03 | Employee requests another employee's payroll | Only own records are returned |
| T04 | Employee opens HR report endpoint | 403 Forbidden |
| T05 | Insert duplicate employee/date attendance | Unique constraint rejects it |
| T06 | Insert approved overlapping leave | Trigger rejects it |
| T07 | Insert negative salary | CHECK/trigger rejects it |
| T08 | Leave end date earlier than start date | CHECK/trigger rejects it |
| T09 | Generate payroll for a month twice | Unique employee/month row is updated, not duplicated |
| T10 | Payroll procedure raises SQL error | Transaction rolls back |

## How to execute database tests
```sql
-- T05: duplicate attendance should fail
INSERT INTO Attendance(employee_id, work_date, attendance_status)
VALUES (1, '2026-09-01', 'PRESENT');

-- T06: overlapping approved leave should fail
INSERT INTO LeaveRequest(employee_id,start_date,end_date,leave_type,leave_status)
VALUES (2,'2026-09-15','2026-09-16','ANNUAL','APPROVED');

-- T07: negative salary should fail
INSERT INTO Salary(employee_id,monthly_basic,allowance,effective_from)
VALUES (1,-100,0,'2026-12-01');
```
Run each test separately and capture the MySQL error/output for your submission. The expected results above are design expectations; record the actual output from your own MySQL installation in your final demonstration.
