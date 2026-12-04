const {test}=require('node:test');const assert=require('node:assert/strict');
process.env.SUPABASE_URL='https://mock.invalid';process.env.SUPABASE_SECRET_KEY='test-only';process.env.SUPABASE_PUBLISHABLE_KEY='test-only';
const handler=require('../api/basar.js');const id='11111111-1111-4111-8111-111111111111',other='22222222-2222-4222-8222-222222222222',ticket='33333333-3333-4333-8333-333333333333';
const token=(aal='aal1')=>'a.'+Buffer.from(JSON.stringify({iat:1700000000,aal})).toString('base64url')+'.b';
let profile,requests,limits,rows;
function reset(role='staff',permissions=[]){profile={id,role,permissions,username:'test',blocked:false,last_seen:new Date().toISOString(),ui_config:{}};requests=[];limits=true;rows=[];}
global.fetch=async (url,opts={})=>{let path=new URL(url).pathname,query=new URL(url).search,body=opts.body?JSON.parse(opts.body):null;requests.push({path,query,method:opts.method||'GET',body});let out;
 if(path==='/auth/v1/user')out={id,factors:[]};
 else if(path.startsWith('/auth/v1/admin/users/'))out={id,email:'test@example.com',factors:[]};
 else if(path==='/auth/v1/token')out={access_token:token()};
 else if(path.endsWith('/rpc/basar_login_attempt_v3'))out=limits;
 else if(path.endsWith('/rpc/basar_note_order_v4'))out={no:67,tracking:ticket,total:300};
 else if(path.endsWith('/rpc/basar_merge_v3'))out=null;
 else if(path.endsWith('/rpc/basar_kitchen_v4'))out={'0':{ready:1,picked:0}};
 else if(path.endsWith('/rpc/basar_move_v4'))out={amount:body.p_amount};
 else if(path.endsWith('/rpc/basar_free_item_v4'))out={no:68,total:body.p_price*body.p_qty};
 else if(path.endsWith('/rpc/basar_doc_change_v4'))out={id:2};
 else if(path.endsWith('/basar_staff')&&opts.method!=='PATCH')out=[profile];
 else if(path.endsWith('/basar_staff'))out=[{...profile,...body}];
 else if(path.endsWith('/basar_team_records')&&(opts.method||'GET')==='GET')out=rows;
 else if(path.endsWith('/basar_orders')&&opts.method==='PATCH')out=[{no:67,status:'Abgeholt'}];
 else if(path.endsWith('/basar_orders'))out=[{no:67,tracking:ticket,items:[]}];
 else if(path.endsWith('/basar_settings'))out=[{paused:false,theme:0,wait:10,config:{}}];
 else if(path.endsWith('/basar_products'))out=[{id:1,name:'Matcha',price:300,stock:7,bestseller:true,cost:100}];
 else out=[];
 return {ok:true,text:async()=>JSON.stringify(out)};
};
async function invoke(action,data={},auth=token()){let status=200,result;const res={setHeader(){},status(s){status=s;return this},json(x){result=x;return this}};await handler({method:'POST',headers:auth?{authorization:'Bearer '+auth}:{},body:{action,...data}},res);return {status,result};}
test('guests cannot read team or merge orders',async()=>{reset();assert.equal((await invoke('recordList',{kind:'chat'},null)).status,401);assert.equal((await invoke('merge',{target:1,source:2},null)).status,401);});
test('cashier cannot merge or access teacher records without permissions',async()=>{reset('staff',['pos']);assert.notEqual((await invoke('merge',{target:1,source:2})).status,200);assert.notEqual((await invoke('recordList',{kind:'schedule'})).status,200);assert(!requests.some(r=>r.path.includes('merge_v3')));});
test('team members see own working time, not others',async()=>{reset('staff',['team']);rows=[{id:ticket,author:id,payload:{assignee:id}},{id:other,author:other,payload:{assignee:other}}];let r=await invoke('recordList',{kind:'time'});assert.equal(r.status,200);assert.equal(r.result.length,1);assert.equal(r.result[0].author,id);});
test('Big Admin merge checks and calls atomic RPC',async()=>{reset('big_admin');let r=await invoke('merge',{target:67,source:68});assert.equal(r.status,200);assert(requests.some(r=>r.path.endsWith('basar_merge_v3')&&r.body.p_target===67));});
test('MFA-required session blocks privileged calls until AAL2',async()=>{reset('big_admin');profile.mfa_required=true;assert.equal((await invoke('merge',{target:67,source:68})).status,403);assert.equal((await invoke('merge',{target:67,source:68},token('aal2'))).status,200);});
test('login rate limit prevents upstream password attempt',async()=>{reset();limits=false;assert.notEqual((await invoke('login',{email:'test',password:'fake'},null)).status,200);assert(!requests.some(r=>r.path==='/auth/v1/token'));});
test('public menu exposes stock but not cost',async()=>{reset();let r=await invoke('menu',{},null);assert.equal(r.status,200);assert.equal(r.result.products[0].stock,7);assert.equal(r.result.products[0].cost,undefined);});
test('removed pickup QR cannot modify orders',async()=>{reset('big_admin');assert.equal((await invoke('pickupQR',{no:67,tracking:ticket})).status,400);assert(!requests.some(r=>r.path.endsWith('/basar_orders')&&r.method==='PATCH'));});
test('guest preorder uses atomic RPC',async()=>{reset();let r=await invoke('order',{name:'Test',items:[{id:1,qty:1}],request:ticket,pickup:'2026-12-02T16:00:00Z'},null);assert.equal(r.status,200);assert(requests.some(r=>r.path.endsWith('basar_note_order_v4')&&r.body.p_pickup));});

test('kitchen role can mark ready but cannot mark pickup or open cash register',async()=>{reset('staff',['kitchen']);assert.equal((await invoke('kitchenStep',{no:67,line:0,step:'ready'})).status,200);assert.notEqual((await invoke('kitchenStep',{no:67,line:0,step:'pick'})).status,200);assert.notEqual((await invoke('cashMove',{amount:100,reason:'test',request:ticket})).status,200);});
test('cash movement requires extra permission and uses idempotent RPC',async()=>{reset('staff',['pos']);assert.notEqual((await invoke('cashMove',{amount:100,reason:'test',request:ticket})).status,200);reset('staff',['pos','cashmoves']);assert.equal((await invoke('cashMove',{amount:-100,reason:'test',request:ticket})).status,200);assert(requests.some(r=>r.path.endsWith('basar_move_v4')&&r.body.p_id===ticket));});
test('expired staff permissions block protected actions',async()=>{reset('staff',['pos','cashmoves']);profile.rights_until='2000-01-01T00:00:00Z';assert.notEqual((await invoke('cashMove',{amount:100,reason:'test',request:ticket})).status,200);});
test('free price only for explicit staff permission',async()=>{reset('staff',['pos']);assert.notEqual((await invoke('freeItem',{name:'Test',price:100,qty:1,request:ticket})).status,200);reset('staff',['pos','freeitem']);assert.equal((await invoke('freeItem',{name:'Test',price:100,qty:1,request:ticket})).status,200);});
test('document correction denied without permission, allowed with permission',async()=>{reset('staff',['pos']);assert.notEqual((await invoke('docChange',{id:1,mode:'void'})).status,200);reset('staff',['documents']);assert.equal((await invoke('docChange',{id:1,mode:'void'})).status,200);});
test('guest note included in atomic order RPC',async()=>{reset();let r=await invoke('order',{name:'Test',items:[{id:1,qty:1}],request:ticket,note:'Ohne Salz'},null);assert.equal(r.status,200);assert(requests.some(r=>r.path.endsWith('basar_note_order_v4')&&r.body.p_note==='Ohne Salz'));});
test('custom roles and snapshot restoration are Big Admin only',async()=>{reset('admin',['accounts','backup']);assert.notEqual((await invoke('customRoles')).status,200);assert.notEqual((await invoke('restoreMaster',{day:'2026-12-03',scope:'design',confirm:'RESTORE'})).status,200);reset('big_admin');assert.notEqual((await invoke('restoreMaster',{day:'2026-12-03',scope:'orders',confirm:'RESTORE'})).status,200);assert.notEqual((await invoke('restoreMaster',{day:'2026-12-03',scope:'design',confirm:'no'})).status,200);});
test('new private administration actions are denied to guests',async()=>{reset();for(let action of ['kitchenList','cashbook','notifications','sessions','customRoles','snapshotList'])assert.equal((await invoke(action,{},null)).status,401);});

test('pickup monitor requires team permission and requests only real active numbers and statuses',async()=>{reset('staff',['pos']);assert.notEqual((await invoke('monitor')).status,200);assert.equal((await invoke('monitor',{},null)).status,401);reset('staff',['monitor']);assert.equal((await invoke('monitor')).status,200);const q=requests.find(x=>x.path.endsWith('/basar_orders')).query;assert.match(q,/test=eq.false/);assert.match(q,/archived=eq.false/);assert.match(q,/select=no,status/);});
