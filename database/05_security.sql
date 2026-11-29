USE velvet_lounge;

-- Create a dedicated application account in local development.
-- Change the password before use; do not use root in a deployed application.
CREATE USER IF NOT EXISTS 'velvet_app'@'localhost' IDENTIFIED BY 'ChangeThis_App_Only_2026!';
GRANT SELECT, INSERT, UPDATE ON velvet_lounge.Employee TO 'velvet_app'@'localhost';
GRANT SELECT, INSERT, UPDATE ON velvet_lounge.Attendance TO 'velvet_app'@'localhost';
GRANT SELECT, INSERT, UPDATE ON velvet_lounge.LeaveRequest TO 'velvet_app'@'localhost';
GRANT SELECT, INSERT, UPDATE ON velvet_lounge.Salary TO 'velvet_app'@'localhost';
GRANT SELECT, INSERT, UPDATE ON velvet_lounge.Payroll TO 'velvet_app'@'localhost';
GRANT SELECT ON velvet_lounge.AppUser TO 'velvet_app'@'localhost';
GRANT EXECUTE ON PROCEDURE velvet_lounge.sp_calculate_salary TO 'velvet_app'@'localhost';
GRANT EXECUTE ON PROCEDURE velvet_lounge.sp_generate_payroll TO 'velvet_app'@'localhost';
FLUSH PRIVILEGES;

-- Application-level RBAC is enforced in server.js:
-- HR_ADMIN: employee, attendance, leave, salary, payroll and report endpoints.
-- EMPLOYEE: only own attendance, own approved/pending leave and own payroll.
