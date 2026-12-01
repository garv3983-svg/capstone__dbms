# Velvet Oak — Bar Payroll & Attendance System

A full-stack Phase 1–5 DBMS capstone presented through a modern bar website.

## Stack
- Frontend: React + Vite + plain CSS
- Backend: Node.js + Express
- Database: MySQL 8
- Authentication: JWT + bcrypt
- RBAC: HR/Admin and Employee
- DBMS features: 3NF schema, procedures, function, triggers, indexes, reports, transactions

## Phase mapping
1. Data modeling: `database/schema.sql` + `database/ER_DIAGRAM.md`
2. Procedural implementation: procedures, function, triggers + seed data in `database/schema.sql`
3. Reports: API report endpoints and indexed queries
4. Security: JWT RBAC, own-record restrictions, transactional payroll update
5. Integration: React website with role-based dashboards

## Setup
1. Install Node.js 20+ and MySQL 8+.
2. Create database:
   `mysql -u root -p < database/schema.sql`
3. Backend:
   `cd backend`
   `npm install`
   copy `.env.example` to `.env` and set MySQL values
   `npm run dev`
4. Frontend:
   `cd frontend`
   `npm install`
   `npm run dev`
5. Open the Vite URL, normally `http://localhost:5173`.

Demo accounts are documented in `database/schema.sql`. Change passwords for real use.
