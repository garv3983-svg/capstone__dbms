DROP DATABASE IF EXISTS velvet_oak_payroll;
CREATE DATABASE velvet_oak_payroll;
USE velvet_oak_payroll;

CREATE TABLE employee (
  employee_id INT PRIMARY KEY AUTO_INCREMENT,
  employee_code VARCHAR(20) NOT NULL UNIQUE,
  first_name VARCHAR(50) NOT NULL,
  last_name VARCHAR(50) NOT NULL,
  email VARCHAR(120) NOT NULL UNIQUE,
  phone VARCHAR(20),
  password_hash VARCHAR(255) NOT NULL,
  role ENUM('HR_ADMIN','EMPLOYEE') NOT NULL DEFAULT 'EMPLOYEE',
  hire_date DATE NOT NULL,
  status ENUM('ACTIVE','INACTIVE') NOT NULL DEFAULT 'ACTIVE',
  department VARCHAR(60) DEFAULT 'Bar Operations',
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE attendance (
  attendance_id INT PRIMARY KEY AUTO_INCREMENT,
  employee_id INT NOT NULL,
  attendance_date DATE NOT NULL,
  check_in TIME,
  check_out TIME,
  status ENUM('PRESENT','ABSENT','HALF_DAY','OFF') NOT NULL DEFAULT 'PRESENT',
  late_minutes INT NOT NULL DEFAULT 0,
  notes VARCHAR(255),
  CONSTRAINT fk_attendance_employee FOREIGN KEY (employee_id) REFERENCES employee(employee_id) ON DELETE CASCADE,
  CONSTRAINT uq_employee_attendance UNIQUE(employee_id, attendance_date),
  CONSTRAINT chk_late_nonnegative CHECK (late_minutes >= 0)
);

CREATE TABLE `leave` (
  leave_id INT PRIMARY KEY AUTO_INCREMENT,
  employee_id INT NOT NULL,
  leave_type ENUM('CASUAL','SICK','PAID','UNPAID') NOT NULL,
  start_date DATE NOT NULL,
  end_date DATE NOT NULL,
  status ENUM('PENDING','APPROVED','REJECTED') NOT NULL DEFAULT 'PENDING',
  reason VARCHAR(255),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_leave_employee FOREIGN KEY (employee_id) REFERENCES employee(employee_id) ON DELETE CASCADE,
  CONSTRAINT chk_leave_dates CHECK (end_date >= start_date)
);

CREATE TABLE salary (
  salary_id INT PRIMARY KEY AUTO_INCREMENT,
  employee_id INT NOT NULL,
  base_salary DECIMAL(12,2) NOT NULL,
  allowances DECIMAL(12,2) NOT NULL DEFAULT 0,
  deductions DECIMAL(12,2) NOT NULL DEFAULT 0,
  effective_from DATE NOT NULL,
  effective_to DATE NULL,
  CONSTRAINT fk_salary_employee FOREIGN KEY (employee_id) REFERENCES employee(employee_id) ON DELETE CASCADE,
  CONSTRAINT chk_salary_nonnegative CHECK (base_salary >= 0 AND allowances >= 0 AND deductions >= 0)
);

CREATE TABLE payroll (
  payroll_id INT PRIMARY KEY AUTO_INCREMENT,
  employee_id INT NOT NULL,
  payroll_month CHAR(7) NOT NULL,
  gross_salary DECIMAL(12,2) NOT NULL,
  tax DECIMAL(12,2) NOT NULL DEFAULT 0,
  net_salary DECIMAL(12,2) NOT NULL,
  generated_on DATE NOT NULL,
  status ENUM('DRAFT','PROCESSED','PAID') NOT NULL DEFAULT 'PROCESSED',
  CONSTRAINT fk_payroll_employee FOREIGN KEY (employee_id) REFERENCES employee(employee_id) ON DELETE CASCADE,
  CONSTRAINT uq_employee_payroll_month UNIQUE(employee_id, payroll_month),
  CONSTRAINT chk_payroll_values CHECK (gross_salary >= 0 AND tax >= 0 AND net_salary >= 0)
);

DELIMITER $$

CREATE FUNCTION calculate_tax(p_gross DECIMAL(12,2))
RETURNS DECIMAL(12,2)
DETERMINISTIC
BEGIN
  IF p_gross <= 25000 THEN RETURN 0;
  ELSEIF p_gross <= 50000 THEN RETURN ROUND((p_gross - 25000) * 0.05, 2);
  ELSEIF p_gross <= 100000 THEN RETURN ROUND(1250 + (p_gross - 50000) * 0.10, 2);
  ELSE RETURN ROUND(6250 + (p_gross - 100000) * 0.15, 2);
  END IF;
END$$

CREATE PROCEDURE calculate_monthly_payroll(
  IN p_employee_id INT,
  IN p_month CHAR(7)
)
BEGIN
  DECLARE v_base DECIMAL(12,2);
  DECLARE v_allow DECIMAL(12,2);
  DECLARE v_ded DECIMAL(12,2);
  DECLARE v_gross DECIMAL(12,2);
  DECLARE v_tax DECIMAL(12,2);
  DECLARE v_net DECIMAL(12,2);

  SELECT base_salary, allowances, deductions INTO v_base, v_allow, v_ded
  FROM salary
  WHERE employee_id = p_employee_id
    AND effective_from <= STR_TO_DATE(CONCAT(p_month,'-01'), '%Y-%m-%d')
    AND (effective_to IS NULL OR effective_to >= STR_TO_DATE(CONCAT(p_month,'-01'), '%Y-%m-%d'))
  ORDER BY effective_from DESC LIMIT 1;

  SET v_gross = v_base + v_allow;
  SET v_tax = calculate_tax(v_gross);
  SET v_net = GREATEST(v_gross - v_tax - v_ded, 0);

  INSERT INTO payroll(employee_id,payroll_month,gross_salary,tax,net_salary,generated_on,status)
  VALUES(p_employee_id,p_month,v_gross,v_tax,v_net,CURDATE(),'PROCESSED')
  ON DUPLICATE KEY UPDATE
    gross_salary=VALUES(gross_salary), tax=VALUES(tax), net_salary=VALUES(net_salary),
    generated_on=CURDATE(), status='PROCESSED';
END$$

CREATE PROCEDURE update_salary_transaction(
  IN p_employee_id INT,
  IN p_base DECIMAL(12,2),
  IN p_allow DECIMAL(12,2),
  IN p_ded DECIMAL(12,2),
  IN p_effective DATE
)
BEGIN
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
  IF p_base < 0 OR p_allow < 0 OR p_ded < 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Salary values cannot be negative';
  END IF;

  UPDATE salary SET effective_to=DATE_SUB(p_effective, INTERVAL 1 DAY)
  WHERE employee_id=p_employee_id AND effective_to IS NULL;

  INSERT INTO salary(employee_id,base_salary,allowances,deductions,effective_from)
  VALUES(p_employee_id,p_base,p_allow,p_ded,p_effective);
  COMMIT;
END$$

CREATE TRIGGER before_leave_insert
BEFORE INSERT ON `leave`
FOR EACH ROW
BEGIN
  IF EXISTS (
    SELECT 1 FROM `leave` l
    WHERE l.employee_id = NEW.employee_id
      AND l.status = 'APPROVED'
      AND NEW.status = 'APPROVED'
      AND NEW.start_date <= l.end_date
      AND NEW.end_date >= l.start_date
  ) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Approved leave dates overlap';
  END IF;
END$$

CREATE TRIGGER before_attendance_insert
BEFORE INSERT ON attendance
FOR EACH ROW
BEGIN
  IF NEW.late_minutes < 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Late minutes cannot be negative';
  END IF;
END$$

DELIMITER ;

CREATE INDEX idx_attendance_employee_date ON attendance(employee_id, attendance_date);
CREATE INDEX idx_attendance_late ON attendance(late_minutes, attendance_date);
CREATE INDEX idx_leave_employee_dates ON `leave`(employee_id, start_date, end_date);
CREATE INDEX idx_payroll_month ON payroll(payroll_month, employee_id);

-- Demo password hash is for the password: password123
INSERT INTO employee(employee_code,first_name,last_name,email,phone,password_hash,role,hire_date,department) VALUES
('VO001','Aarav','Sharma','aarav@velvetoak.test','9000000001','$2b$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llCz7p1KJY3l5Qe9V8YQW','HR_ADMIN','2024-01-10','Management'),
('VO002','Riya','Mehta','riya@velvetoak.test','9000000002','$2b$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llCz7p1KJY3l5Qe9V8YQW','EMPLOYEE','2024-02-15','Bar'),
('VO003','Kabir','Singh','kabir@velvetoak.test','9000000003','$2b$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llCz7p1KJY3l5Qe9V8YQW','EMPLOYEE','2024-03-01','Bar'),
('VO004','Anaya','Gupta','anaya@velvetoak.test','9000000004','$2b$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llCz7p1KJY3l5Qe9V8YQW','EMPLOYEE','2024-04-12','Kitchen'),
('VO005','Vihaan','Verma','vihaan@velvetoak.test','9000000005','$2b$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llCz7p1KJY3l5Qe9V8YQW','EMPLOYEE','2024-05-20','Bar'),
('VO006','Ishita','Kapoor','ishita@velvetoak.test','9000000006','$2b$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llCz7p1KJY3l5Qe9V8YQW','EMPLOYEE','2024-06-18','Events'),
('VO007','Arjun','Malik','arjun@velvetoak.test','9000000007','$2b$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llCz7p1KJY3l5Qe9V8YQW','EMPLOYEE','2024-07-02','Security'),
('VO008','Myra','Bansal','myra@velvetoak.test','9000000008','$2b$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llCz7p1KJY3l5Qe9V8YQW','EMPLOYEE','2024-08-11','Bar'),
('VO009','Reyansh','Joshi','reyansh@velvetoak.test','9000000009','$2b$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llCz7p1KJY3l5Qe9V8YQW','EMPLOYEE','2024-09-09','Kitchen'),
('VO010','Sara','Khanna','sara@velvetoak.test','9000000010','$2b$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llCz7p1KJY3l5Qe9V8YQW','EMPLOYEE','2024-10-14','Events');

INSERT INTO salary(employee_id,base_salary,allowances,deductions,effective_from) VALUES
(1,90000,10000,1500,'2026-01-01'),(2,42000,5000,500,'2026-01-01'),(3,39000,4500,400,'2026-01-01'),
(4,36000,4000,300,'2026-01-01'),(5,41000,4500,400,'2026-01-01'),(6,38000,6000,350,'2026-01-01'),
(7,40000,3500,450,'2026-01-01'),(8,43000,5000,500,'2026-01-01'),(9,37000,4500,300,'2026-01-01'),(10,44000,6000,450,'2026-01-01');

INSERT INTO attendance(employee_id,attendance_date,check_in,check_out,status,late_minutes)
SELECT e.employee_id, d.attendance_date,
       CASE WHEN DAY(d.attendance_date)%5=0 THEN '10:12:00' ELSE '09:55:00' END,
       '18:05:00','PRESENT',CASE WHEN DAY(d.attendance_date)%5=0 THEN 12 ELSE 0 END
FROM employee e
JOIN (
  SELECT '2026-01-05' attendance_date UNION ALL SELECT '2026-01-12' UNION ALL SELECT '2026-01-19' UNION ALL SELECT '2026-01-26'
  UNION ALL SELECT '2026-02-05' UNION ALL SELECT '2026-02-12' UNION ALL SELECT '2026-02-19' UNION ALL SELECT '2026-02-26'
  UNION ALL SELECT '2026-03-05' UNION ALL SELECT '2026-03-12' UNION ALL SELECT '2026-03-19' UNION ALL SELECT '2026-03-26'
) d ON 1=1;

INSERT INTO `leave`(employee_id,leave_type,start_date,end_date,status,reason)
VALUES (2,'PAID','2026-02-10','2026-02-11','APPROVED','Personal work'),
       (5,'SICK','2026-03-03','2026-03-04','APPROVED','Recovery'),
       (8,'CASUAL','2026-01-20','2026-01-20','PENDING','Family event');

CALL calculate_monthly_payroll(1,'2026-01');
CALL calculate_monthly_payroll(2,'2026-01');
CALL calculate_monthly_payroll(3,'2026-01');
CALL calculate_monthly_payroll(4,'2026-01');
CALL calculate_monthly_payroll(5,'2026-01');
CALL calculate_monthly_payroll(6,'2026-01');
CALL calculate_monthly_payroll(7,'2026-01');
CALL calculate_monthly_payroll(8,'2026-01');
CALL calculate_monthly_payroll(9,'2026-01');
CALL calculate_monthly_payroll(10,'2026-01');
