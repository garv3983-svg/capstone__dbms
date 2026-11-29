CREATE DATABASE IF NOT EXISTS velvet_lounge;
USE velvet_lounge;

CREATE TABLE IF NOT EXISTS Employee (
  employee_id INT AUTO_INCREMENT PRIMARY KEY,
  first_name VARCHAR(60) NOT NULL,
  last_name VARCHAR(60) NOT NULL,
  email VARCHAR(120) NOT NULL UNIQUE,
  phone VARCHAR(20),
  job_title VARCHAR(60) NOT NULL,
  hire_date DATE NOT NULL,
  employment_status ENUM('ACTIVE','INACTIVE') NOT NULL DEFAULT 'ACTIVE'
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS Attendance (
  attendance_id INT AUTO_INCREMENT PRIMARY KEY,
  employee_id INT NOT NULL,
  work_date DATE NOT NULL,
  check_in TIME,
  check_out TIME,
  attendance_status ENUM('PRESENT','ABSENT','HALF_DAY','ON_LEAVE') NOT NULL,
  late_minutes INT NOT NULL DEFAULT 0,
  CONSTRAINT fk_attendance_employee FOREIGN KEY (employee_id)
    REFERENCES Employee(employee_id) ON DELETE RESTRICT,
  CONSTRAINT uq_employee_work_date UNIQUE (employee_id, work_date),
  CONSTRAINT chk_late_minutes CHECK (late_minutes >= 0),
  CONSTRAINT chk_attendance_times CHECK (check_out IS NULL OR check_in IS NULL OR check_out > check_in)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS LeaveRequest (
  leave_id INT AUTO_INCREMENT PRIMARY KEY,
  employee_id INT NOT NULL,
  start_date DATE NOT NULL,
  end_date DATE NOT NULL,
  leave_type ENUM('ANNUAL','SICK','PERSONAL','UNPAID') NOT NULL,
  leave_status ENUM('PENDING','APPROVED','REJECTED') NOT NULL DEFAULT 'PENDING',
  reason VARCHAR(255),
  CONSTRAINT fk_leave_employee FOREIGN KEY (employee_id)
    REFERENCES Employee(employee_id) ON DELETE RESTRICT,
  CONSTRAINT chk_leave_dates CHECK (end_date >= start_date)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS Salary (
  salary_id INT AUTO_INCREMENT PRIMARY KEY,
  employee_id INT NOT NULL,
  monthly_basic DECIMAL(10,2) NOT NULL,
  allowance DECIMAL(10,2) NOT NULL DEFAULT 0,
  effective_from DATE NOT NULL,
  effective_to DATE NULL,
  CONSTRAINT fk_salary_employee FOREIGN KEY (employee_id)
    REFERENCES Employee(employee_id) ON DELETE RESTRICT,
  CONSTRAINT chk_salary_nonnegative CHECK (monthly_basic >= 0 AND allowance >= 0),
  CONSTRAINT chk_salary_effective_dates CHECK (effective_to IS NULL OR effective_to >= effective_from),
  INDEX idx_salary_employee_dates (employee_id, effective_from, effective_to)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS Payroll (
  payroll_id INT AUTO_INCREMENT PRIMARY KEY,
  employee_id INT NOT NULL,
  pay_month DATE NOT NULL COMMENT 'First day of the payroll month',
  gross_pay DECIMAL(10,2) NOT NULL,
  tax_deduction DECIMAL(10,2) NOT NULL,
  other_deductions DECIMAL(10,2) NOT NULL DEFAULT 0,
  net_pay DECIMAL(10,2) NOT NULL,
  generated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_payroll_employee FOREIGN KEY (employee_id)
    REFERENCES Employee(employee_id) ON DELETE RESTRICT,
  CONSTRAINT uq_employee_pay_month UNIQUE (employee_id, pay_month),
  CONSTRAINT chk_payroll_amounts CHECK (
    gross_pay >= 0 AND tax_deduction >= 0 AND other_deductions >= 0 AND net_pay >= 0
  ),
  INDEX idx_payroll_month_employee (pay_month, employee_id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS AppUser (
  user_id INT AUTO_INCREMENT PRIMARY KEY,
  employee_id INT NULL,
  username VARCHAR(60) NOT NULL UNIQUE,
  password_hash VARCHAR(255) NOT NULL,
  role ENUM('HR_ADMIN','EMPLOYEE') NOT NULL,
  CONSTRAINT fk_appuser_employee FOREIGN KEY (employee_id)
    REFERENCES Employee(employee_id) ON DELETE SET NULL,
  CONSTRAINT uq_appuser_employee UNIQUE (employee_id)
) ENGINE=InnoDB;
