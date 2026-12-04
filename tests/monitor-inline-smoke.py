from pathlib import Path
from playwright.sync_api import sync_playwright
root=Path(__file__).resolve().parent.parent/'public'
html=(root/'abholmonitor.html').read_text().replace('<link rel="stylesheet" href="/abholmonitor.css">','<style>'+(root/'abholmonitor.css').read_text()+'</style>').replace('<script src="/abholmonitor.js"></script>','<script>Object.defineProperty(window,"opener",{value:window});window.postMessage=()=>{};</script><script>'+(root/'abholmonitor.js').read_text()+'</script>')
with sync_playwright() as p:
 b=p.chromium.launch(executable_path='/usr/bin/chromium',headless=True,args=['--no-sandbox','--disable-dev-shm-usage']);page=b.new_page(viewport={'width':1400,'height':900});err=[];page.on('pageerror',lambda e:err.append(str(e)));page.set_content(html)
 def send(data):page.evaluate('d=>dispatchEvent(new MessageEvent("message",{origin:location.origin,source:window,data:{channel:"7g2-pickup-v5",...d}}))',data)
 send({'type':'orders','rows':[{'no':67,'status':'Neu'},{'no':68,'status':'In Vorbereitung'},{'no':69,'status':'Abholbereit'},{'no':70,'status':'Abgeholt'},{'no':'71','status':'Neu'}]});assert page.locator('#preparing .number').all_text_contents()==['67','68'];assert page.locator('#ready .number').all_text_contents()==['69'];assert page.locator('#state').inner_text()=='● Live'
 send({'type':'orders','rows':[{'no':67,'status':'Abholbereit'},{'no':72,'status':'Neu'}]});assert page.locator('#preparing .number').all_text_contents()==['72'];assert page.locator('#ready .number').all_text_contents()==['67'];send({'type':'error'});assert page.locator('.number').count()==0;assert 'Verbindung gestört'==page.locator('#state').inner_text();send({'type':'orders','rows':[{'no':67,'status':'Abholbereit'}]});send({'type':'locked'});assert page.locator('.number').count()==0;assert not err,err
 print('Monitor inline: state changes, filtered statuses, removed orders, error and locked display passed.');b.close()
