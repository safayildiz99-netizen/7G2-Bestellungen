/* Standalone read-only pickup display. Only order numbers and status cross windows. */
(() => {
  let screen=null, busyMonitor=false, generation=0, timer=null;
  const allowed=()=>!!me&&!locked&&!!(can('monitor')||can('orders'));
  const send=(type,extra={})=>{if(screen&&!screen.closed)screen.postMessage({channel:'7g2-pickup-v5',type,...extra},location.origin)};
  const clear=()=>{generation++;send('locked');};
  async function update(){
    if(!screen||screen.closed){if(timer){clearInterval(timer);timer=null}screen=null;return;}
    if(!allowed()){clear();return;}
    if(busyMonitor)return;
    busyMonitor=true;const g=generation,t=token;
    try{
      const rows=await api('monitor');
      if(g!==generation||t!==token||!allowed())return;
      if(!Array.isArray(rows))throw Error('Ungültige Monitorantwort');
      const valid=rows.filter(o=>Number.isSafeInteger(o.no)&&o.no>0&&['Neu','In Vorbereitung','Abholbereit'].includes(o.status));
      send('orders',{rows:valid.map(o=>({no:o.no,status:o.status})),at:Date.now()});
    }catch(e){if(g===generation){if([401,403].includes(e.status))send('locked');else send('error');}}
    finally{busyMonitor=false;}
  }
  window.openPickupMonitor=()=>{
    if(!allowed())return;
    if(screen&&!screen.closed){screen.focus();update();return;}
    screen=window.open('/abholmonitor.html','7g2-pickup-display','popup,width=1200,height=800');
    if(!screen){alert('Bitte Pop-ups für diese Website erlauben und erneut versuchen.');return;}
    generation++;if(timer)clearInterval(timer);timer=setInterval(update,3000);
  };
  addEventListener('message',e=>{if(e.origin===location.origin&&e.source===screen&&e.data?.channel==='7g2-pickup-v5'&&e.data.type==='ready'){if(allowed())update();else send('locked');}});
  const previousRender=render;
  render=function(){previousRender();if(page!=='monitor'||!allowed())return;const el=$('monitor');if(!el)return;const panel=document.createElement('div');panel.className='monitor-launch';const btn=document.createElement('button');btn.textContent='Abholmonitor in eigenem Fenster öffnen';btn.onclick=window.openPickupMonitor;panel.append(btn);const p=document.createElement('p');p.textContent='Nur dieses Fenster im Bildschirmteilen auswählen. Die Kasse kann im Hauptfenster weiter bedient werden.';panel.append(p);el.before(panel);};
  const previousNav=nav;
  nav=function(){previousNav();if(!allowed())return;const b=document.createElement('button');b.className='secondary';b.textContent='Abholanzeige öffnen';b.onclick=window.openPickupMonitor;$('nav').append(b);};
  const previousLogout=logout;
  logout=async function(){clear();await previousLogout();};
  addEventListener('pagehide',clear);
})();
