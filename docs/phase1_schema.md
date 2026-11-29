# Phase 1 – Data Modeling & Schema Design

## Business rules
1. One employee can have many attendance records; each attendance record belongs to one employee.
2. One employee can submit many leave requests; each request belongs to one employee.
3. One employee can have multiple salary revisions over time; each salary row belongs to one employee.
4. One employee can receive many monthly payroll records; each payroll row belongs to one employee.
5. An employee may have zero or one application login. An HR/Admin login is not linked to an employee.

## ER diagram
```mermaid
erDiagram
    EMPLOYEE ||--o{ ATTENDANCE : records
    EMPLOYEE ||--o{ LEAVE_REQUEST : submits
    EMPLOYEE ||--o{ SALARY : has_revisions
    EMPLOYEE ||--o{ PAYROLL : receives
    EMPLOYEE o|--o| APP_USER : login
    EMPLOYEE {
      int employee_id PK
      string first_name
      string last_name
      string email UK
      string job_title
      date hire_date
    }
    ATTENDANCE {
      int attendance_id PK
      int employee_id FK
      date work_date
      time check_in
      time check_out
      string attendance_status
      int late_minutes
    }
    LEAVE_REQUEST {
      int leave_id PK
      int employee_id FK
      date start_date
      date end_date
      string leave_type
      string leave_status
    }
    SALARY {
      int salary_id PK
      int employee_id FK
      decimal monthly_basic
      decimal allowance
      date effective_from
      date effective_to
    }
    PAYROLL {
      int payroll_id PK
      int employee_id FK
      date pay_month
      decimal gross_pay
      decimal tax_deduction
      decimal other_deductions
      decimal net_pay
    }
    APP_USER {
      int user_id PK
      int employee_id FK
      string username UK
      string password_hash
      string role
    }
```

## Relational schema
- Employee(**employee_id**, first_name, last_name, email, phone, job_title, hire_date, employment_status)
- Attendance(**attendance_id**, employee_id FK, work_date, check_in, check_out, attendance_status, late_minutes), UNIQUE(employee_id, work_date)
- LeaveRequest(**leave_id**, employee_id FK, start_date, end_date, leave_type, leave_status, reason)
- Salary(**salary_id**, employee_id FK, monthly_basic, allowance, effective_from, effective_to)
- Payroll(**payroll_id**, employee_id FK, pay_month, gross_pay, tax_deduction, other_deductions, net_pay), UNIQUE(employee_id, pay_month)
- AppUser(**user_id**, employee_id FK NULL, username, password_hash, role)

## Normalization to 3NF
- **1NF:** All columns contain atomic values; repeating attendance, leave and payroll events are separate rows.
- **2NF:** Every non-key attribute depends on its table's whole primary key. Event rows use a single-column surrogate PK; employee/date and employee/month uniqueness are separately enforced.
- **3NF:** Employee contact/job attributes are stored only in Employee. Attendance facts depend on attendance_id; leave facts depend on leave_id; salary revision facts depend on salary_id; monthly payroll values depend on payroll_id. Employee names are not copied into transaction tables. No non-key attribute is used to determine another non-key attribute.
- Salary revisions are effective-dated rather than overwriting past salary information. Payroll stores a finalized monthly snapshot.

## Constraints
Primary keys, foreign keys, UNIQUE, CHECK, NOT NULL and ENUM constraints are implemented in `database/01_schema.sql`. Leave overlap and salary validation triggers are implemented in Phase 2.
