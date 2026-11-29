const $ = s => document.querySelector(s);
let currentUser = null;
const esc = v => String(v ?? '').replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
async function api(url, options={}) {
  const res = await fetch('/api'+url,{headers:{'Content-Type':'application/json'},...options});
  const data = await res.json().catch(()=>({}));
  if(!res.ok) throw new Error(data.error || 'Request failed');
  return data;
}
function notify(msg,error=false){const n=$('#notice');n.textContent=msg;n.classList.remove('hidden','error');if(error)n.classList.add('error');}
function table(headers,rows){if(!rows.length)return '<div class="empty">No records found.</div>';return `<div class="table-wrap"><table><thead><tr>${headers.map(h=>`<th>${h}</th>`).join('')}</tr></thead><tbody>${rows.join('')}</tbody></table></div>`;}
function row(vals){return `<tr>${vals.map(v=>`<td>${esc(v)}</td>`).join('')}</tr>`;}
function navSetup(){document.querySelectorAll('.nav').forEach(b=>b.addEventListener('click',()=>{document.querySelectorAll('.nav').forEach(x=>x.classList.remove('active'));b.classList.add('active');loadView(b.dataset.view)}));}
function setSignedIn(user){currentUser=user;$('#loginPanel').classList.toggle('hidden',!!user);$('#appPanel').classList.toggle('hidden',!user);$('#logoutBtn').classList.toggle('hidden',!user);$('#userLabel').textContent=user?`${user.username} · ${user.role==='HR_ADMIN'?'HR / ADMIN':'EMPLOYEE'}`:'Signed out';document.querySelectorAll('[data-hr]').forEach(x=>x.classList.toggle('hidden',user?.role!=='HR_ADMIN'));if(user)loadView('dashboard');}
$('#loginForm').addEventListener('submit',async e=>{e.preventDefault();try{const f=new FormData(e.target);const d=await api('/login',{method:'POST',body:JSON.stringify(Object.fromEntries(f))});setSignedIn(d.user);notify('Welcome to the staff desk.')}catch(err){notify(err.message,true)}});
$('#logoutBtn').addEventListener('click',async()=>{await api('/logout',{method:'POST'});setSignedIn(null)});
navSetup();
async function loadView(view){
  const titles={dashboard:'Overview',employees:'Employee Directory',attendance:'Attendance',payroll:'Payroll & Salary Slips',reports:'Reports'};$('#pageTitle').textContent=titles[view]||'Overview';
  try{
    if(view==='dashboard') return currentUser.role==='HR_ADMIN'?dashboardHR():dashboardEmployee();
    if(view==='employees') return employees();
    if(view==='attendance') return attendance();
    if(view==='payroll') return payroll();
    if(view==='reports') return reports();
  }catch(e){notify(e.message,true)}
}
async function dashboardHR(){
 const d=await api('/dashboard');
 $('#view').innerHTML=`<div class="cards">${[['Active employees',d.employees],['Present today',d.today_present],['Pending leave',d.pending_leave],['Current month net payroll',Number(d.payroll_total).toLocaleString('en-IN',{style:'currency',currency:'INR'})]].map(x=>`<div class="stat"><small>${x[0]}</small><strong>${x[1]}</strong></div>`).join('')}</div><div class="panel"><span class="eyebrow">MANAGEMENT CONSOLE</span><h2>Good evening.</h2><p>Manage your people, review attendance, and prepare monthly payroll from one workspace.</p></div>`;
}
async function dashboardEmployee(){
 const d=await api('/dashboard');
 $('#view').innerHTML=`<div class="panel"><span class="eyebrow">YOUR WORKSPACE</span><h2>Welcome, ${esc(currentUser.username)}.</h2><p>Your personal attendance and salary records are shown below.</p></div><div class="panel"><div class="panel-head"><h3>Recent attendance</h3></div>${table(['Date','Check in','Check out','Status','Late minutes'],d.attendance.map(x=>row([x.work_date,x.check_in,x.check_out,x.attendance_status,x.late_minutes])))}</div><div class="panel"><div class="panel-head"><h3>Recent salary slips</h3></div>${table(['Month','Gross','Tax','Net pay'],d.payroll.map(x=>row([x.pay_month,x.gross_pay,x.tax_deduction,x.net_pay])))}</div>`;
}
async function employees(){
 const rows=await api('/employees');
 $('#view').innerHTML=`<div class="panel"><div class="panel-head"><h3>Add employee</h3></div><form id="addEmployee" class="form-grid">
 <label>First name<input name="first_name" required></label><label>Last name<input name="last_name" required></label><label>Email<input name="email" type="email" required></label><label>Phone<input name="phone"></label><label>Job title<input name="job_title" required></label><label>Hire date<input name="hire_date" type="date" required></label><button class="primary">Save employee</button></form></div>
 <div class="panel"><div class="panel-head"><h3>Team directory</h3><span class="eyebrow">${rows.length} RECORDS</span></div>${table(['ID','Name','Email','Job title','Hire date','Status'],rows.map(x=>row([x.employee_id,x.first_name+' '+x.last_name,x.email,x.job_title,x.hire_date,x.employment_status])))}</div>`;
 $('#addEmployee').onsubmit=async e=>{e.preventDefault();try{await api('/employees',{method:'POST',body:JSON.stringify(Object.fromEntries(new FormData(e.target)))});notify('Employee added.');employees()}catch(err){notify(err.message,true)}};
}
async function attendance(){
 const rows=await api('/attendance');
 let form='';
 if(currentUser.role==='HR_ADMIN'){
 const emps=await api('/employees');
 form=`<div class="panel"><div class="panel-head"><h3>Record attendance</h3></div><form id="addAttendance" class="form-grid">
 <label>Employee<select name="employee_id">${emps.map(e=>`<option value="${e.employee_id}">${esc(e.first_name+' '+e.last_name)}</option>`).join('')}</select></label>
 <label>Work date<input type="date" name="work_date" required></label><label>Status<select name="attendance_status"><option>PRESENT</option><option>HALF_DAY</option><option>ABSENT</option></select></label>
 <label>Check in<input type="time" name="check_in"></label><label>Check out<input type="time" name="check_out"></label><label>Late minutes<input type="number" name="late_minutes" min="0" value="0"></label><button class="primary">Save attendance</button></form></div>`;
 }
 $('#view').innerHTML=`${form}<div class="panel"><div class="panel-head"><h3>${currentUser.role==='HR_ADMIN'?'Attendance register':'My attendance'}</h3></div>${table(['Employee','Date','Check in','Check out','Status','Late min'],rows.map(x=>row([x.first_name+' '+x.last_name,x.work_date,x.check_in,x.check_out,x.attendance_status,x.late_minutes])))}</div>`;
 const f=$('#addAttendance');if(f)f.onsubmit=async e=>{e.preventDefault();try{await api('/attendance',{method:'POST',body:JSON.stringify(Object.fromEntries(new FormData(f)))});notify('Attendance saved.');attendance()}catch(err){notify(err.message,true)}};
}
async function payroll(){
 const rows=await api('/payroll');
 const form=currentUser.role==='HR_ADMIN'?`<div class="panel"><div class="panel-head"><h3>Generate monthly payroll</h3></div><form id="genPayroll" class="toolbar"><label>Payroll month<input type="date" name="pay_month" value="2026-11-01" required></label><button class="primary">Generate payroll</button></form><p class="hint">The stored procedure calculates gross pay, a sample 5% tax deduction and net pay.</p></div>`:'';
 $('#view').innerHTML=`${form}<div class="panel"><div class="panel-head"><h3>${currentUser.role==='HR_ADMIN'?'Payroll register':'My salary slips'}</h3></div>${table(['Employee','Month','Gross pay','Tax','Other deductions','Net pay'],rows.map(x=>row([x.first_name+' '+x.last_name,x.pay_month,x.gross_pay,x.tax_deduction,x.other_deductions,x.net_pay])))}</div>`;
 const f=$('#genPayroll');if(f)f.onsubmit=async e=>{e.preventDefault();try{await api('/payroll/generate',{method:'POST',body:JSON.stringify(Object.fromEntries(new FormData(f)))});notify('Payroll generated successfully.');payroll()}catch(err){notify(err.message,true)}};
}
async function reports(){
 const [att,late]=await Promise.all([api('/reports/attendance?month=2026-11'),api('/reports/late')]);
 $('#view').innerHTML=`<div class="panel"><div class="panel-head"><h3>Monthly attendance summary · Nov 2026</h3></div>${table(['ID','Employee','Present','Half days','Absent','Late marks','Late minutes'],att.map(x=>row([x.employee_id,x.employee_name,x.present_days,x.half_days,x.absent_days,x.late_marks,x.total_late_minutes])))}</div><div class="panel"><div class="panel-head"><h3>Late marks report</h3></div>${table(['ID','Employee','Date','Check in','Late minutes'],late.map(x=>row([x.employee_id,x.employee_name,x.work_date,x.check_in,x.late_minutes])))}</div>`;
}
(async()=>{try{const d=await api('/me');if(d.user)setSignedIn(d.user)}catch(e){}})();
