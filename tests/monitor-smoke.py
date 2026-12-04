from pathlib import Path
from playwright.sync_api import sync_playwright
import json,mimetypes
root=Path(__file__).resolve().parent.parent/'public'
rows=[{'no':67,'status':'Neu'},{'no':68,'status':'In Vorbereitung'},{'no':69,'status':'Abholbereit'}]
profile={'id':'11111111-1111-4111-8111-111111111111','role':'big_admin','permissions':[],'username':'test','ui_config':{}}
failed=False
with sync_playwright() as p:
 b=p.chromium.launch(executable_path='/usr/bin/chromium',headless=True,args=['--no-sandbox','--disable-dev-shm-usage']);ctx=b.new_context();errors=[]
 def route(r):
  path=r.request.url.split('7g2.test',1)[1].split('?')[0]
  if path=='/api/basar':
   a=r.request.post_data_json['action'];data={'menu':{'products':[],'settings':{'theme':0,'paused':False,'wait':10,'config':{}},'popular':[]},'login':{'token':'mock'},'mfaInfo':{'required':False},'me':profile,'report':{'orders':[],'payments':[],'expenses':[],'shifts':[],'goal':0},'admin':{'settings':{'config':{}}},'monitor':rows}.get(a,[])
   if a=='me' and failed:r.fulfill(status=503,json={'error':'temporär'});return
   r.fulfill(json=data);return
  f=root/('index.html' if path=='/' else path.lstrip('/'))
  if f.is_file():r.fulfill(body=f.read_bytes(),content_type=mimetypes.guess_type(str(f))[0] or 'application/octet-stream')
  else:r.fulfill(status=404,body='not found')
 ctx.route('https://7g2.test/**',route)
 page=ctx.new_page();page.on('pageerror',lambda e:errors.append(str(e)));page.goto('https://7g2.test/');page.get_by_role('button',name='Team-Login').click();page.locator('#email').fill('test');page.locator('#password').fill('test-password');page.locator('form button').click();page.get_by_role('button',name='Abholanzeige öffnen').wait_for()
 with page.expect_popup() as pop: page.get_by_role('button',name='Abholanzeige öffnen').click()
 screen=pop.value;screen.on('pageerror',lambda e:errors.append(str(e)));screen.locator('#ready .number').wait_for();assert screen.locator('#ready .number').all_text_contents()==['69'];assert screen.locator('#preparing .number').all_text_contents()==['67','68']
 rows[:]=[{'no':67,'status':'Abholbereit'},{'no':70,'status':'Neu'}];screen.wait_for_function("document.querySelector('#ready .number')?.textContent==='67'",timeout=10000);assert screen.locator('#preparing .number').all_text_contents()==['70']
 failed=True;page.wait_for_timeout(5500);assert page.get_by_role('button',name='Abmelden').is_visible();failed=False
 page.get_by_role('button',name='Abmelden').click();screen.wait_for_function("!document.querySelector('.number')",timeout=10000);assert not errors,errors
 print('Popup: live update, preparation/ready, removal, temporary error session preserved, logout hides numbers; no JavaScript errors.')
 b.close()
