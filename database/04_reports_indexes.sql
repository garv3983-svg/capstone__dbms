USE velvet_lounge;

-- Report indexes. The unique key on Attendance(employee_id, work_date) also
-- supports employee/date lookups; this index supports monthly date filtering.
CREATE INDEX idx_attendance_work_date ON Attendance(work_date);
CREATE INDEX idx_attendance_late_date ON Attendance(late_minutes, work_date);
CREATE INDEX idx_leave_employee_status_dates ON LeaveRequest(employee_id, leave_status, start_date, end_date);

-- Monthly attendance summary
SELECT employee_id,
       DATE_FORMAT(work_date,'%Y-%m') AS attendance_month,
       SUM(attendance_status='PRESENT') AS present_days,
       SUM(attendance_status='HALF_DAY') AS half_days,
       SUM(attendance_status='ABSENT') AS absent_days,
       SUM(late_minutes > 0) AS late_marks,
       SUM(late_minutes) AS total_late_minutes
FROM Attendance
WHERE work_date >= '2026-09-01' AND work_date < '2026-12-01'
GROUP BY employee_id, DATE_FORMAT(work_date,'%Y-%m')
ORDER BY employee_id, attendance_month;

-- Salary slip for one employee/month (example employee 1, November 2026)
SELECT e.employee_id, CONCAT(e.first_name,' ',e.last_name) AS employee_name,
       p.pay_month, p.gross_pay, p.tax_deduction, p.other_deductions, p.net_pay
FROM Payroll p JOIN Employee e ON e.employee_id=p.employee_id
WHERE p.employee_id=1 AND p.pay_month='2026-11-01';

-- Late marks report
SELECT e.employee_id, CONCAT(e.first_name,' ',e.last_name) AS employee_name,
       a.work_date, a.check_in, a.late_minutes
FROM Attendance a JOIN Employee e ON e.employee_id=a.employee_id
WHERE a.late_minutes > 0
  AND a.work_date >= '2026-09-01' AND a.work_date < '2026-12-01'
ORDER BY a.work_date, e.employee_id;

-- Optimization demonstration:
-- Run EXPLAIN before creating idx_attendance_work_date, then create it and run again.
EXPLAIN
SELECT employee_id, COUNT(*) AS days_present
FROM Attendance
WHERE work_date >= '2026-10-01' AND work_date < '2026-11-01'
GROUP BY employee_id;
