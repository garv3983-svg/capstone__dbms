USE velvet_lounge;
DELIMITER $$

DROP TRIGGER IF EXISTS trg_leave_no_overlap_insert$$
CREATE TRIGGER trg_leave_no_overlap_insert
BEFORE INSERT ON LeaveRequest
FOR EACH ROW
BEGIN
  IF NEW.end_date < NEW.start_date THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Leave end date must not be before start date';
  END IF;
  IF NEW.leave_status = 'APPROVED' AND EXISTS (
    SELECT 1 FROM LeaveRequest lr
    WHERE lr.employee_id = NEW.employee_id
      AND lr.leave_status = 'APPROVED'
      AND NEW.start_date <= lr.end_date
      AND NEW.end_date >= lr.start_date
  ) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Approved leave dates overlap';
  END IF;
END$$

DROP TRIGGER IF EXISTS trg_leave_no_overlap_update$$
CREATE TRIGGER trg_leave_no_overlap_update
BEFORE UPDATE ON LeaveRequest
FOR EACH ROW
BEGIN
  IF NEW.end_date < NEW.start_date THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Leave end date must not be before start date';
  END IF;
  IF NEW.leave_status = 'APPROVED' AND EXISTS (
    SELECT 1 FROM LeaveRequest lr
    WHERE lr.employee_id = NEW.employee_id
      AND lr.leave_id <> OLD.leave_id
      AND lr.leave_status = 'APPROVED'
      AND NEW.start_date <= lr.end_date
      AND NEW.end_date >= lr.start_date
  ) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Approved leave dates overlap';
  END IF;
END$$

DROP TRIGGER IF EXISTS trg_salary_validate_insert$$
CREATE TRIGGER trg_salary_validate_insert
BEFORE INSERT ON Salary
FOR EACH ROW
BEGIN
  IF NEW.monthly_basic < 0 OR NEW.allowance < 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Salary components cannot be negative';
  END IF;
END$$

DROP TRIGGER IF EXISTS trg_salary_validate_update$$
CREATE TRIGGER trg_salary_validate_update
BEFORE UPDATE ON Salary
FOR EACH ROW
BEGIN
  IF NEW.monthly_basic < 0 OR NEW.allowance < 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Salary components cannot be negative';
  END IF;
END$$

DROP PROCEDURE IF EXISTS sp_calculate_salary$$
CREATE PROCEDURE sp_calculate_salary(
  IN p_employee_id INT,
  IN p_pay_month DATE,
  OUT p_gross DECIMAL(10,2),
  OUT p_tax DECIMAL(10,2),
  OUT p_net DECIMAL(10,2)
)
BEGIN
  DECLARE v_basic DECIMAL(10,2) DEFAULT 0;
  DECLARE v_allowance DECIMAL(10,2) DEFAULT 0;
  DECLARE v_month_days INT DEFAULT 30;
  DECLARE v_present_days INT DEFAULT 0;
  DECLARE v_tax_rate DECIMAL(5,4) DEFAULT 0.0500;

  SELECT monthly_basic, allowance INTO v_basic, v_allowance
  FROM Salary
  WHERE employee_id = p_employee_id
    AND effective_from <= LAST_DAY(p_pay_month)
    AND (effective_to IS NULL OR effective_to >= p_pay_month)
  ORDER BY effective_from DESC LIMIT 1;

  SELECT COUNT(*) INTO v_present_days
  FROM Attendance
  WHERE employee_id = p_employee_id
    AND work_date >= p_pay_month
    AND work_date <= LAST_DAY(p_pay_month)
    AND attendance_status IN ('PRESENT','HALF_DAY');

  SET p_gross = ROUND((v_basic + v_allowance) * LEAST(v_present_days, v_month_days) / v_month_days, 2);
  SET p_tax = ROUND(p_gross * v_tax_rate, 2);
  SET p_net = GREATEST(0, p_gross - p_tax);
END$$

DROP PROCEDURE IF EXISTS sp_generate_payroll$$
CREATE PROCEDURE sp_generate_payroll(IN p_pay_month DATE)
BEGIN
  DECLARE done INT DEFAULT 0;
  DECLARE v_employee_id INT;
  DECLARE v_gross DECIMAL(10,2);
  DECLARE v_tax DECIMAL(10,2);
  DECLARE v_net DECIMAL(10,2);
  DECLARE emp_cursor CURSOR FOR
    SELECT employee_id FROM Employee WHERE employment_status = 'ACTIVE';
  DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = 1;

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
  OPEN emp_cursor;
  payroll_loop: LOOP
    FETCH emp_cursor INTO v_employee_id;
    IF done = 1 THEN LEAVE payroll_loop; END IF;

    CALL sp_calculate_salary(v_employee_id, p_pay_month, v_gross, v_tax, v_net);

    INSERT INTO Payroll(employee_id, pay_month, gross_pay, tax_deduction, other_deductions, net_pay)
    VALUES(v_employee_id, DATE_FORMAT(p_pay_month, '%Y-%m-01'), v_gross, v_tax, 0, v_net)
    ON DUPLICATE KEY UPDATE
      gross_pay = VALUES(gross_pay),
      tax_deduction = VALUES(tax_deduction),
      net_pay = VALUES(net_pay),
      generated_at = CURRENT_TIMESTAMP;
  END LOOP;
  CLOSE emp_cursor;
  COMMIT;
END$$
DELIMITER ;
