import express from 'express';
import cors from 'cors';
import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import 'dotenv/config';
import { pool } from './db.js';

const app=express();
app.use(cors({origin:process.env.CLIENT_URL||'http://localhost:5173'}));
app.use(express.json());

function tokenFor(user){return jwt.sign({id:user.employee_id,role:user.role},process.env.JWT_SECRET,{expiresIn:'8h'});}
function auth(req,res,next){
 try{req.user=jwt.verify((req.headers.authorization||'').replace('Bearer ',''),process.env.JWT_SECRET);next();}
 catch(e){return res.status(401).json({message:'Unauthorized'});}
}
function admin(req,res,next){if(req.user.role!=='HR_ADMIN')return res.status(403).json({message:'HR/Admin access required'});next();}

app.get('/api/health',(_,res)=>res.json({ok:true,name:'Velvet Oak'}));

app.post('/api/auth/register',async(req,res)=>{
 try{
  const {firstName,lastName,email,phone,password}=req.body;
  if(!firstName||!lastName||!email||!password) return res.status(400).json({message:'Required fields missing'});
  const [exists]=await pool.query('SELECT employee_id FROM employee WHERE email=?',[email]);
  if(exists.length)return res.status(409).json({message:'Account already exists'});
  const hash=await bcrypt.hash(password,10);
  const [r]=await pool.query(`INSERT INTO employee(employee_code,first_name,last_name,email,phone,password_hash,role,hire_date) VALUES(?,?,?,?,?,?, 'EMPLOYEE',CURDATE())`,
   ['VO'+Date.now().toString().slice(-6),firstName,lastName,email,phone||null,hash]);
  res.status(201).json({message:'Account created',employeeId:r.insertId});
 }catch(e){res.status(500).json({message:e.message});}
});

app.post('/api/auth/login',async(req,res)=>{
 try{
  const [rows]=await pool.query('SELECT * FROM employee WHERE email=? AND status="ACTIVE"',[req.body.email]);
  if(!rows.length||!(await bcrypt.compare(req.body.password,rows[0].password_hash)))return res.status(401).json({message:'Invalid email or password'});
  const u=rows[0];res.json({token:tokenFor(u),user:{id:u.employee_id,name:u.first_name+' '+u.last_name,role:u.role,email:u.email}});
 }catch(e){res.status(500).json({message:e.message});}
});

app.get('/api/me',auth,async(req,res)=>{const [r]=await pool.query('SELECT employee_id,first_name,last_name,email,role,department FROM employee WHERE employee_id=?',[req.user.id]);res.json(r[0]);});

app.get('/api/menu',(_,res)=>res.json([
 {id:1,name:'Velvet Negroni',type:'Signature Cocktail',price:650,description:'Bitter orange, botanical gin and vermouth.'},
 {id:2,name:'Oak Barrel Old Fashioned',type:'Signature Cocktail',price:750,description:'Smoked oak, bourbon and bitters.'},
 {id:3,name:'Midnight Espresso',type:'Signature Cocktail',price:700,description:'Coffee, cacao and a smooth spirit blend.'},
 {id:4,name:'Golden Highball',type:'Classic',price:550,description:'Citrus, soda and a crisp spirit base.'},
 {id:5,name:'Rosemary Zero',type:'Zero Proof',price:350,description:'Rosemary, citrus and sparkling botanicals.'},
 {id:6,name:'Oakhouse Platter',type:'Kitchen',price:900,description:'A shareable selection of bar bites.'}
]));

app.get('/api/attendance',auth,async(req,res)=>{
 const id=req.user.role==='HR_ADMIN'&&req.query.employeeId?req.query.employeeId:req.user.id;
 const [r]=await pool.query(`SELECT attendance_id,attendance_date,check_in,check_out,status,late_minutes FROM attendance WHERE employee_id=? ORDER BY attendance_date DESC LIMIT 100`,[id]);
 res.json(r);
});
app.get('/api/payroll',auth,async(req,res)=>{
 const id=req.user.role==='HR_ADMIN'&&req.query.employeeId?req.query.employeeId:req.user.id;
 const [r]=await pool.query(`SELECT payroll_month,gross_salary,tax,net_salary,generated_on,status FROM payroll WHERE employee_id=? ORDER BY payroll_month DESC`,[id]);
 res.json(r);
});
app.get('/api/employees',auth,admin,async(_,res)=>{
 const [r]=await pool.query(`SELECT employee_id,employee_code,first_name,last_name,email,role,department,status,hire_date FROM employee ORDER BY employee_id`);
 res.json(r);
});
app.get('/api/reports/attendance-summary',auth,admin,async(req,res)=>{
 const month=req.query.month||'2026-01';
 const [r]=await pool.query(`SELECT e.employee_code,CONCAT(e.first_name,' ',e.last_name) employee,
 SUM(a.status='PRESENT') present_days,SUM(a.status='ABSENT') absent_days,
 SUM(a.late_minutes>0) late_days,SUM(a.late_minutes) late_minutes
 FROM employee e LEFT JOIN attendance a ON e.employee_id=a.employee_id AND DATE_FORMAT(a.attendance_date,'%Y-%m')=?
 GROUP BY e.employee_id ORDER BY e.employee_code`,[month]);res.json(r);
});
app.get('/api/reports/late-marks',auth,admin,async(req,res)=>{
 const [r]=await pool.query(`SELECT e.employee_code,CONCAT(e.first_name,' ',e.last_name) employee,a.attendance_date,a.late_minutes
 FROM attendance a JOIN employee e ON e.employee_id=a.employee_id WHERE a.late_minutes>0 ORDER BY a.attendance_date DESC`);res.json(r);
});
app.post('/api/payroll/generate',auth,admin,async(req,res)=>{
 try{const [emps]=await pool.query('SELECT employee_id FROM employee WHERE status="ACTIVE"');
  const month=req.body.month||new Date().toISOString().slice(0,7);
  for(const e of emps) await pool.query('CALL calculate_monthly_payroll(?,?)',[e.employee_id,month]);
  res.json({message:`Payroll generated for ${month}`,count:emps.length});
 }catch(e){res.status(400).json({message:e.message});}
});
app.post('/api/salary/update',auth,admin,async(req,res)=>{
 const {employeeId,base,allowances,deductions,effectiveFrom}=req.body;
 try{await pool.query('CALL update_salary_transaction(?,?,?,?,?)',[employeeId,base,allowances,deductions,effectiveFrom||new Date()]);
 res.json({message:'Salary updated transactionally'});}catch(e){res.status(400).json({message:e.message});}
});
app.post('/api/attendance',auth,async(req,res)=>{
 try{await pool.query(`INSERT INTO attendance(employee_id,attendance_date,check_in,check_out,status,late_minutes,notes) VALUES(?,?,?,?,?,?,?)`,
 [req.user.id,req.body.date,req.body.checkIn||null,req.body.checkOut||null,req.body.status||'PRESENT',req.body.lateMinutes||0,req.body.notes||null]);
 res.status(201).json({message:'Attendance saved'});}catch(e){res.status(400).json({message:e.message});}
});

app.use((_,res)=>res.status(404).json({message:'Route not found'}));
app.listen(process.env.PORT||5000,()=>console.log(`Velvet Oak API running on ${process.env.PORT||5000}`));
