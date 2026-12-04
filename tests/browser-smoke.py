from pathlib import Path
from playwright.sync_api import sync_playwright
import re,json
root=Path(__file__).resolve().parent.parent/'public'
html=(root/'index.html').read_text()
# On an about:blank page no browser origin storage is available, so stub storage and network.
profile={'id':'11111111-1111-4111-8111-111111111111','username':'test','role':'big_admin','permissions':[],'ui_config':{}}
products=[{'id':1,'name':'Matcha','price':300,'pic':0,'stock':9,'sauce':False,'active':True},{'id':2,'name':'Nachos','price':200,'pic':2,'stock':10,'sauce':True,'active':True}]
settings={'theme':0,'paused':False,'wait':10,'config':{}}
order={'no':67,'items':[{'name':'Matcha','qty':2,'price':300,'cost':120,'sauce':'','id':1}],'customer':'Test','total':600,'discount':0,'tip':0,'paid':True,'status':'In Vorbereitung','created':'2026-12-03T14:00:00Z','pickup_at':None,'kitchen':{},'payments':[],'note':'Bitte ohne Eis'}
doc={'id':1,'kind':'Rechnung','document_no':'R-1','customer':'Test','total':300,'lines':[{'name':'Matcha','qty':1,'price':300}],'style':{'sender':'7G2','color':'#173b29'},'created':'2026-12-03T14:00:00Z'}
mock='''<script>
(()=>{for(let k of ['localStorage','sessionStorage']){let d={};Object.defineProperty(window,k,{value:{getItem:k=>d[k]??null,setItem:(k,v)=>d[k]=String(v),removeItem:k=>delete d[k]}})};window.BroadcastChannel=class{postMessage(){}close(){}};window.fetch=async (url,opt)=>{let b=JSON.parse(opt.body),a=b.action;window.mockRequests.push(b);let v=window.mockResponses[a]??[];if(a==='kitchenStep'){window.mockResponses.kitchenList[0].kitchen={'0':{ready:1,picked:0}};v={ok:true}};return {ok:true,json:async()=>v}}})();
window.mockRequests=[];window.mockResponses=MOCK;
</script>'''.replace('MOCK',json.dumps({'menu':{'products':products,'settings':settings,'popular':[1]},'login':{'token':'mock'},'me':profile,'mfaInfo':{'required':False,'verified':False},'admin':{'products':products,'settings':settings},'orders':[order],'kitchenList':[order],'shift':{'opening':1000,'expected':1000,'register_no':1},'report':{'orders':[order],'payments':[],'expenses':[],'shifts':[],'goal':0},'accounts':[profile],'customRoles':[],'sessions':[],'snapshotList':[{'day':'2026-12-03'}],'notifications':{'orders':[order],'maintenance':False},'docs':[doc]}))
html=html.replace('<script>',mock+'<script>',1)
html=re.sub(r'<script src="/([^"/]+)"></script>',lambda m:'<script>'+ (root/m[1]).read_text()+'</script>',html)
html=html.replace('<link rel="stylesheet" href="/operations.css">','<style>'+(root/'operations.css').read_text()+'</style>')
with sync_playwright() as p:
 b=p.chromium.launch(executable_path='/usr/bin/chromium',headless=True,args=['--no-sandbox','--disable-dev-shm-usage'])
 page=b.new_page();err=[];page.on('pageerror',lambda e:err.append(str(e)));page.on('dialog',lambda d:d.accept())
 page.set_content(html,wait_until='domcontentloaded');page.wait_for_timeout(300)
 assert 'Unser Angebot' in page.locator('#main').inner_text(),(err,page.locator('#main').inner_text())
 page.evaluate("go('home')");page.wait_for_timeout(150);assert 'Beliebt am Basar' in page.locator('#main').inner_text(),(err,page.locator('#main').inner_text())
 page.evaluate("go('login')");page.locator('#email').fill('test');page.locator('#password').fill('mock-password');page.locator('form button').click();page.wait_for_timeout(150)
 page.evaluate("go('kitchen')");page.wait_for_timeout(150);assert 'Küchenmonitor' in page.locator('#main').inner_text();page.get_by_role('button',name='+ 1 fertig').click();page.wait_for_timeout(150);assert 'Fertig 1/2' in page.locator('#main').inner_text()
 page.evaluate("go('operations')");page.wait_for_timeout(150);assert 'Individuelle Rollen' in page.locator('#main').inner_text();assert page.get_by_role('button',name='Stammdaten wiederherstellen').is_visible();page.get_by_role('button',name='Neue Rolle').click();assert page.locator('dialog').is_visible();page.get_by_role('button',name='Abbrechen',exact=True).click()
 page.evaluate("go('pos')");page.wait_for_timeout(150);assert page.get_by_role('button',name='Geldeinlage').is_visible();assert page.get_by_role('button',name='Freier Artikel als neuer Bon').is_visible()
 page.evaluate("go('documents')");page.wait_for_timeout(150);assert page.get_by_role('button',name='Korrigieren').is_visible()
 page.evaluate("go('report')");page.wait_for_timeout(150);assert 'Produktmargen' in page.locator('#main').inner_text()
 page.get_by_role('button',name='Ansicht',exact=True).click();page.locator('dialog [name=theme]').select_option('dark');page.get_by_role('button',name='Speichern',exact=True).click();page.wait_for_timeout(150);assert page.locator('html').get_attribute('data-ops-theme')=='dark'
 print('Browser inline mock smoke test passed, errors:',err);assert not err,err
 b.close()
