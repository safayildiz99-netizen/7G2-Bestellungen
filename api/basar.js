module.exports=async function(req,res){
 res.setHeader('Cache-Control','no-store');
 if(req.method!=='POST')return res.status(405).json({error:'POST erforderlich'});
 const url=process.env.SUPABASE_URL, secret=process.env.SUPABASE_SECRET_KEY, pub=process.env.SUPABASE_PUBLISHABLE_KEY;
 if(!url||!secret||!pub)return res.status(503).json({error:'Supabase noch nicht eingerichtet'});
 let b;try{b=typeof req.body==='string'?JSON.parse(req.body):req.body||{}}catch{return res.status(400).json({error:'Ungültige Anfrage'})}
 async function call(path,opts={},key=secret,token){const r=await fetch(url.replace(/\/$/,'')+path,{...opts,headers:{apikey:key,...(token?{Authorization:'Bearer '+token}:{}),'Content-Type':'application/json',...opts.headers}}); const t=await r.text();let j=t?JSON.parse(t):null;if(!r.ok)throw Error(j?.msg||j?.message||j?.error_description||'Datenbankfehler');return j;}
 const get=(p)=>call('/rest/v1/'+p), write=(p,method,data)=>call('/rest/v1/'+p,{method,body:JSON.stringify(data),headers:{Prefer:'return=representation'}});
 try{
 if(b.action==='menu')return res.json({products:await get('basar_products?active=eq.true&order=id'),settings:(await get('basar_settings?id=eq.1'))[0]});
 if(b.action==='order')return res.json(await write('rpc/basar_place','POST',{p_name:b.name,p_items:b.items}));
 if(b.action==='status'){if(!Number.isSafeInteger(b.no))throw Error('Ungültige Nummer');let rows=await get('basar_orders?no=eq.'+b.no+'&select=no,status,paid');return res.json(rows[0]||null);}
 if(b.action==='monitor')return res.json(await get('basar_orders?status=in.(Neu,In%20Vorbereitung,Abholbereit)&select=no,status&order=no'));
 if(b.action==='login'){let j=await call('/auth/v1/token?grant_type=password',{method:'POST',body:JSON.stringify({email:b.email,password:b.password})},pub);return res.json({token:j.access_token});}
 let token=req.headers.authorization?.replace(/^Bearer /,'');if(!token)return res.status(401).json({error:'Anmeldung erforderlich'});
 let u=await call('/auth/v1/user',{},pub,token);if(!/^[a-f0-9-]{36}$/i.test(u.id))throw Error('Ungültiger Benutzer');
 let staff=(await get('basar_staff?id=eq.'+u.id))[0];if(!staff||staff.blocked)return res.status(403).json({error:'Kein Teamzugriff'});
 const can=k=>staff.role==='admin'||staff.permissions.includes(k);const requireRight=k=>{if(!can(k))throw Error('Keine Berechtigung')};
 if(b.action==='me')return res.json({role:staff.role,permissions:staff.permissions,email:u.email});
 if(b.action==='orders'){if(!can('orders')&&!can('pos')&&!can('report'))throw Error('Keine Berechtigung');return res.json(await get('basar_orders?select='+((can('orders')||can('pos'))?'no,customer,items,total,status,paid,created,paid_at':'no,total,status,paid,created,paid_at')+'&order=no.desc'));}
 if(b.action==='update'){if(!Number.isSafeInteger(b.no))throw Error('Ungültige Nummer');let patch={};if(b.paid===true){requireRight('pos');patch.paid=true;patch.paid_at=new Date().toISOString();}else{requireRight('orders');if(!['In Vorbereitung','Abholbereit','Abgeholt','Storniert'].includes(b.status))throw Error('Status ungültig');patch.status=b.status;}let filter='basar_orders?no=eq.'+b.no+'&status=not.in.(Storniert,Abgeholt)';if(b.paid===true||b.status==='Storniert')filter+='&paid=eq.false';if(b.status==='Abgeholt')filter+='&paid=eq.true';let rows=await write(filter,'PATCH',patch);if(!rows.length)throw Error('Änderung nicht zulässig oder bereits durchgeführt');return res.json({ok:true});}
 if(staff.role!=='admin')return res.status(403).json({error:'Nur Big Admin'});
 if(b.action==='admin')return res.json({products:await get('basar_products?order=id'),staff:await get('basar_staff?order=id'),settings:(await get('basar_settings?id=eq.1'))[0]});
 if(b.action==='settings')return res.json(await write('basar_settings?id=eq.1','PATCH',{paused:!!b.paused,theme:Math.max(0,Math.min(3,Number(b.theme)||0)),wait:Math.max(0,Math.min(180,Number(b.wait)||0))}));
 if(b.action==='product'){let p={name:String(b.name||'').trim().slice(0,100),price:Number(b.price),active:!!b.active,sauce:!!b.sauce};if(!p.name||!Number.isSafeInteger(p.price)||p.price<0||p.price>100000)throw Error('Produkt ungültig');return res.json(await write('basar_products'+(Number.isSafeInteger(b.id)&&b.id>0?'?id=eq.'+b.id:''),Number.isSafeInteger(b.id)&&b.id>0?'PATCH':'POST',p));}
 if(b.action==='rights'){if(!/^[a-f0-9-]{36}$/i.test(b.id)||b.id===u.id)throw Error('Konto ungültig');return res.json(await write('basar_staff?id=eq.'+b.id+'&role=eq.staff','PATCH',{permissions:['orders','pos','report'].filter(x=>b.permissions?.includes(x)),blocked:!!b.blocked}));}
 return res.status(400).json({error:'Unbekannte Aktion'});
 }catch(e){return res.status(400).json({error:String(e.message||'Fehler').slice(0,200)});}
};
