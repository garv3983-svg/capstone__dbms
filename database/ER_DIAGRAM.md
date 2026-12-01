# Phase 1 ER Diagram

```mermaid
erDiagram
    EMPLOYEE ||--o{ ATTENDANCE : records
    EMPLOYEE ||--o{ LEAVE : requests
    EMPLOYEE ||--o{ SALARY : has
    EMPLOYEE ||--o{ PAYROLL : receives

    EMPLOYEE {
      INT employee_id PK
      VARCHAR employee_code UK
      VARCHAR first_name
      VARCHAR last_name
      VARCHAR email UK
      VARCHAR phone
      ENUM role
      DATE hire_date
      ENUM status
    }

    ATTENDANCE {
      INT attendance_id PK
      INT employee_id FK
      DATE attendance_date
      TIME check_in
      TIME check_out
      ENUM status
      INT late_minutes
    }

    LEAVE {
      INT leave_id PK
      INT employee_id FK
      ENUM leave_type
      DATE start_date
      DATE end_date
      ENUM status
      VARCHAR reason
    }

    SALARY {
      INT salary_id PK
      INT employee_id FK
      DECIMAL base_salary
      DECIMAL allowances
      DECIMAL deductions
      DATE effective_from
      DATE effective_to
    }

    PAYROLL {
      INT payroll_id PK
      INT employee_id FK
      CHAR payroll_month
      DECIMAL gross_salary
      DECIMAL tax
      DECIMAL net_salary
      DATE generated_on
      ENUM status
    }
```

The five required entities are unchanged across all phases. Additional attributes support the application without changing the core relational model.
