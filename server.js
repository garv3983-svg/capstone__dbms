require('dotenv').config();
const express = require('express');
const session = require('express-session');
const mysql = require('mysql2/promise');
const bcrypt = require('bcryptjs');
const path = require('path');

const app = express();
const pool = mysql.createPool({
  host: process.env.DB_HOST || 'localhost',
  port: Number(process.env.DB_PORT || 3306),
  user: process.env.DB_USER || 'root',
  password: process.env.DB_PASSWORD || '',
  database: process.env.DB_NAME || 'velvet_lounge',
  waitForConnections: true,
  connectionLimit: 10,
  dateStrings: true
});

app.use(express.json());
app.use(session({
  secret: process.env.SESSION_SECRET || 'local-coursework-secret-change-me',
  resave: false, saveUninitialized: false,
  cookie: { httpOnly: true, sameSite: 'lax', secure: false, maxAge: 2 * 60 * 60 * 1000 }
}));
app.use(express.static(path.join(__dirname, 'public')));

const asyncRoute = fn => (req,res,next) => Promise.resolve(fn(req,res,next)).catch(next);
function requireAuth(req,res,next) {
  if (!req.session.user) return res.status(401).json({error:'Please log in first'});
  next();
}
function requireHR(req,res,next) {
  if (!req.session.user) return res.status(401).json({error:'Please log in first'});
  if (req.session.user.role !== 'HR_ADMIN') return res.status(403).json({error:'HR/Admin access required'});
  next();
}

app.post('/api/login', asyncRoute(async (req,res) => {
  const {username,password} = req.body || {};
  if (!username || !password) return res.status(400).json({error:'Username and password are required'});
  const [rows] = await pool.execute('SELECT user_id, employee_id, username, password_hash, role FROM AppUser WHERE username=?', [username]);
  if (!rows.length || !(await bcrypt.compare(password, rows[0].password_hash)))
    return res.status(401).json({error:'Invalid username or password'});
  req.session.user = {user_id:rows[0].user_id, employee_id:rows[0].employee_id, username:rows[0].username, role:rows[0].role};
  res.json({user:req.session.user});
}));
app.post('/api/logout', (req,res) => req.session.destroy(() => res.json({ok:true})));
app.get('/api/me', (req,res) => res.json({user:req.session.user || null}));

app.get('/api/dashboard', requireAuth, asyncRoute(async (req,res) => {
  if (req.session.user.role === 'HR_ADMIN') {
    const [[{employees}]] = await pool.query("SELECT COUNT(*) employees FROM Employee WHERE employment_status='ACTIVE'");
    const [[{today_present}]] = await pool.query("SELECT COUNT(*) today_present FROM Attendance WHERE work_date=CURDATE() AND attendance_status IN ('PRESENT','HALF_DAY')");
    const [[{pending_leave}]] = await pool.query("SELECT COUNT(*) pending_leave FROM LeaveRequest WHERE leave_status='PENDING'");
    const [[{payroll_total}]] = await pool.query("SELECT COALESCE(SUM(net_pay),0) payroll_total FROM Payroll WHERE pay_month=DATE_FORMAT(CURDATE(),'%Y-%m-01')");
    return res.json({employees,today_present,pending_leave,payroll_total});
  }
  const id = req.session.user.employee_id;
  const [attendance] = await pool.execute('SELECT work_date,check_in,check_out,attendance_status,late_minutes FROM Attendance WHERE employee_id=? ORDER BY work_date DESC LIMIT 10',[id]);
  const [payroll] = await pool.execute('SELECT pay_month,gross_pay,tax_deduction,net_pay FROM Payroll WHERE employee_id=? ORDER BY pay_month DESC LIMIT 6',[id]);
  res.json({attendance,payroll});
}));

app.get('/api/employees', requireHR, asyncRoute(async (req,res) => {
  const [rows] = await pool.query('SELECT employee_id,first_name,last_name,email,phone,job_title,hire_date,employment_status FROM Employee ORDER BY employee_id');
  res.json(rows);
}));
app.post('/api/employees', requireHR, asyncRoute(async (req,res) => {
  const {first_name,last_name,email,phone,job_title,hire_date} = req.body || {};
  if (!first_name || !last_name || !email || !job_title || !hire_date) return res.status(400).json({error:'Complete all required employee fields'});
  const [r] = await pool.execute('INSERT INTO Employee(first_name,last_name,email,phone,job_title,hire_date) VALUES(?,?,?,?,?,?)',[first_name,last_name,email,phone || null,job_title,hire_date]);
  res.status(201).json({employee_id:r.insertId});
}));

app.get('/api/attendance', requireAuth, asyncRoute(async (req,res) => {
  const isHR = req.session.user.role === 'HR_ADMIN';
  const sql = `SELECT a.attendance_id,a.employee_id,e.first_name,e.last_name,a.work_date,a.check_in,a.check_out,a.attendance_status,a.late_minutes
               FROM Attendance a JOIN Employee e ON e.employee_id=a.employee_id
               ${isHR ? '' : 'WHERE a.employee_id=?'} ORDER BY a.work_date DESC LIMIT 200`;
  const [rows] = isHR ? await pool.query(sql) : await pool.execute(sql,[req.session.user.employee_id]);
  res.json(rows);
}));
app.post('/api/attendance', requireHR, asyncRoute(async (req,res) => {
  const {employee_id,work_date,check_in,check_out,attendance_status,late_minutes} = req.body || {};
  if (!employee_id || !work_date || !attendance_status) return res.status(400).json({error:'Employee, date and status are required'});
  const [r] = await pool.execute('INSERT INTO Attendance(employee_id,work_date,check_in,check_out,attendance_status,late_minutes) VALUES(?,?,?,?,?,?)',
    [employee_id,work_date,check_in || null,check_out || null,attendance_status,Number(late_minutes || 0)]);
  res.status(201).json({attendance_id:r.insertId});
}));

app.get('/api/payroll', requireAuth, asyncRoute(async (req,res) => {
  const isHR = req.session.user.role === 'HR_ADMIN';
  const sql = `SELECT p.payroll_id,p.employee_id,e.first_name,e.last_name,p.pay_month,p.gross_pay,p.tax_deduction,p.other_deductions,p.net_pay
               FROM Payroll p JOIN Employee e ON e.employee_id=p.employee_id
               ${isHR ? '' : 'WHERE p.employee_id=?'} ORDER BY p.pay_month DESC,p.employee_id`;
  const [rows] = isHR ? await pool.query(sql) : await pool.execute(sql,[req.session.user.employee_id]);
  res.json(rows);
}));
app.post('/api/payroll/generate', requireHR, asyncRoute(async (req,res) => {
  const {pay_month} = req.body || {};
  if (!pay_month || !/^\d{4}-\d{2}-\d{2}$/.test(pay_month)) return res.status(400).json({error:'Use YYYY-MM-01 for the payroll month'});
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    await conn.query('CALL sp_generate_payroll(?)',[pay_month]);
    await conn.commit();
    res.json({ok:true,message:'Payroll generated successfully'});
  } catch (e) {
    await conn.rollback();
    throw e;
  } finally { conn.release(); }
}));

app.get('/api/reports/attendance', requireHR, asyncRoute(async (req,res) => {
  const month = req.query.month || '2026-11';
  if (!/^\d{4}-\d{2}$/.test(month)) return res.status(400).json({error:'Month must be YYYY-MM'});
  const [rows] = await pool.execute(
    `SELECT e.employee_id,CONCAT(e.first_name,' ',e.last_name) employee_name,
     SUM(a.attendance_status='PRESENT') present_days,
     SUM(a.attendance_status='HALF_DAY') half_days,
     SUM(a.attendance_status='ABSENT') absent_days,
     SUM(a.late_minutes>0) late_marks,SUM(a.late_minutes) total_late_minutes
     FROM Employee e LEFT JOIN Attendance a ON a.employee_id=e.employee_id AND DATE_FORMAT(a.work_date,'%Y-%m')=?
     GROUP BY e.employee_id,e.first_name,e.last_name ORDER BY e.employee_id`,[month]);
  res.json(rows);
}));
app.get('/api/reports/late', requireHR, asyncRoute(async (req,res) => {
  const [rows] = await pool.query(`SELECT e.employee_id,CONCAT(e.first_name,' ',e.last_name) employee_name,
    a.work_date,a.check_in,a.late_minutes FROM Attendance a JOIN Employee e ON e.employee_id=a.employee_id
    WHERE a.late_minutes>0 ORDER BY a.work_date DESC LIMIT 200`);
  res.json(rows);
}));

app.use((err,req,res,next) => {
  console.error(err);
  if (err.code === 'ER_DUP_ENTRY') return res.status(409).json({error:'Duplicate record: check employee/date or employee/month uniqueness'});
  if (err.sqlState === '45000') return res.status(400).json({error:err.sqlMessage || 'Validation failed'});
  res.status(500).json({error:'Server error. Check the terminal for details.'});
});

const port = Number(process.env.PORT || 3000);
app.listen(port, () => console.log(`Velvet Lounge running at http://localhost:${port}`));
