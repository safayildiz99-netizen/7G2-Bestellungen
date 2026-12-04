'use strict';
(() => {
 const $=id=>document.getElementById(id);let last=0,signature='';const parent=window.opener;
 function status(text,state,notice){$('state').textContent=text;$('state').dataset.state=state;$('notice').textContent=notice;}
 function paint(id,numbers,empty){const el=$(id);el.replaceChildren();if(!numbers.length){const p=document.createElement('p');p.className='empty';p.textContent=empty;el.append(p);return;}for(const n of numbers){const x=document.createElement('div');x.className='number';x.textContent=String(n);el.append(x);}}
 function hide(text){last=0;signature='';paint('preparing',[],text);paint('ready',[],text);}
 function request(){if(parent&&!parent.closed)parent.postMessage({channel:'7g2-pickup-v5',type:'ready'},location.origin);else{hide('Keine Live-Daten');status('Nicht verbunden','error','Im Team-Bereich über „Abholanzeige öffnen“ starten.');}}
 addEventListener('message',e=>{if(e.origin!==location.origin||e.source!==parent||e.data?.channel!=='7g2-pickup-v5')return;const d=e.data;
 if(d.type==='locked'){hide('Anzeige pausiert');status('Nicht verbunden','error','Team-Anmeldung oder Monitorberechtigung erforderlich.');return;}
 if(d.type==='error'){hide('Keine Live-Daten');status('Verbindung gestört','error','Automatischer neuer Versuch …');return;}
 if(d.type!=='orders'||!Array.isArray(d.rows))return;
 const rows=d.rows.filter(x=>Number.isSafeInteger(x.no)&&x.no>0&&['Neu','In Vorbereitung','Abholbereit'].includes(x.status));
 const a=[...new Set(rows.filter(x=>x.status!=='Abholbereit').map(x=>x.no))].sort((a,b)=>a-b),b=[...new Set(rows.filter(x=>x.status==='Abholbereit').map(x=>x.no))].sort((a,b)=>a-b);const sig=JSON.stringify([a,b]);if(sig!==signature){paint('preparing',a,'Keine Bestellungen');paint('ready',b,'Noch nichts abholbereit');signature=sig;}last=Date.now();status('● Live','live','Nur Bestellnummern · Aktualisiert '+new Date(last).toLocaleTimeString('de-DE',{hour:'2-digit',minute:'2-digit',second:'2-digit'}));
 });
 function tick(){const now=new Date();$('clock').textContent=now.toLocaleTimeString('de-DE',{hour:'2-digit',minute:'2-digit'});if(last&&Date.now()-last>15000){hide('Keine Live-Daten');status('Verbindung unterbrochen','error','Bitte das Team-Fenster geöffnet lassen.');}}
 $('full').addEventListener('click',async()=>{try{if(document.fullscreenElement)await document.exitFullscreen();else if(document.documentElement.requestFullscreen)await document.documentElement.requestFullscreen();else status('Vollbild nicht verfügbar','error','Bitte das Browserfenster maximieren.');}catch{status('Vollbild nicht verfügbar','error','Bitte das Browserfenster maximieren.');}});
 document.addEventListener('fullscreenchange',()=>{$('full').textContent=document.fullscreenElement?'Vollbild verlassen':'Vollbild'});
 request();tick();setInterval(tick,1000);setInterval(()=>{if(!last||Date.now()-last>8000)request()},4000);
})();
