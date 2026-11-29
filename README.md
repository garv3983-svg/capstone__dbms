# Velvet Lounge – Staff Management System

A connected five-phase DBMS project for a hospitality venue's **staff administration**:
employee records, attendance, leave, payroll, salary slips, reports and role-based access.
It does not manage alcohol sales or service.

## Stack
- MySQL 8.0+
- Node.js 18+
- Express, mysql2, bcryptjs, express-session
- HTML, CSS and vanilla JavaScript

## Quick start (Windows PowerShell)
1. Install MySQL 8 and Node.js 18 or newer.
2. Open a terminal in this folder and install dependencies:
   ```powershell
   npm install
   ```
3. Create the database and load all SQL:
   ```powershell
   mysql -u root -p < database/complete_setup.sql
   ```
   If your MySQL client does not support `<` in PowerShell, run:
   ```powershell
   Get-Content .\database\complete_setup.sql | mysql -u root -p
   ```
4. Copy `.env.example` to `.env` and enter your MySQL password.
5. Start:
   ```powershell
   npm start
   ```
6. Open http://localhost:3000

## Demo accounts
The setup script creates demo users. Passwords are:
- HR/Admin: `Admin@123`
- Employee: `Staff@123`

Change these passwords before any real deployment. Demo credentials are for local coursework only.

## Phase mapping
| Phase | Files |
|---|---|
| 1 – Data modeling | `docs/phase1_schema.md`, `database/01_schema.sql` |
| 2 – Procedures/triggers/data | `database/02_routines_triggers.sql`, `database/03_sample_data.sql` |
| 3 – Reports/indexes | `database/04_reports_indexes.sql` |
| 4 – Security/testing | `database/05_security.sql`, `docs/phase4_testing.md`, API role checks |
| 5 – Integration/UI | `server.js`, `public/`, this README |

## Important notes
- The five core business tables are `Employee`, `Attendance`, `LeaveRequest`, `Salary`, and `Payroll`.
- The schema is shared across every phase; do not rename or replace these tables.
- `Payroll` stores one finalized payroll record per employee per month.
- Attendance is unique per employee per work date.
- Approved leave ranges cannot overlap for the same employee.
- The web app uses parameterized SQL queries and role checks. Employee accounts can view only their own records.
- For a production deployment, use HTTPS, a persistent session store, secret rotation, backups, audit logging and a dedicated least-privilege database account.

## Project structure
```text
Velvet_Lounge_Staff_Management/
├── database/
│   ├── 01_schema.sql
│   ├── 02_routines_triggers.sql
│   ├── 03_sample_data.sql
│   ├── 04_reports_indexes.sql
│   ├── 05_security.sql
│   └── complete_setup.sql
├── docs/
│   ├── phase1_schema.md
│   └── phase4_testing.md
├── public/
│   ├── index.html
│   ├── styles.css
│   └── app.js
├── .env.example
├── package.json
├── server.js
└── README.md
```
