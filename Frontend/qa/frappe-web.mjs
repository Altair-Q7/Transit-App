import { chromium } from 'playwright';
import { mkdir, writeFile, readFile } from 'node:fs/promises';
import assert from 'node:assert/strict';
const base=process.env.BASE_URL||'http://127.0.0.1:5173';
const api=process.env.API_URL||'http://127.0.0.1:8001';
const out=new URL('./artifacts/',import.meta.url);await mkdir(out,{recursive:true});
const result={checks:[],pages:[],requests:[],errors:[],map:{}};
const browser=await chromium.launch({executablePath:process.env.CHROME_EXECUTABLE||'/opt/brave-bin/brave',headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
let schoolSession, schoolWorkspace;
const reg='WEB-QA-261204';
const fileBytes=await readFile(new URL('../../Backend/frappe-bench-app/sarathy/sarathy/resources/demo-assets/insurance.png',import.meta.url));
async function login(page,platform=false){
 const sessionPath=platform?process.env.PLATFORM_SESSION_FILE:process.env.SCHOOL_SESSION_FILE;
 if(sessionPath){
  const session=JSON.parse(await readFile(sessionPath,'utf8'));
  await page.addInitScript(token=>{if(!sessionStorage.getItem('sarathy-refresh-session-v1'))sessionStorage.setItem('sarathy-refresh-session-v1',token)},session.refreshToken);
  await page.goto(base);await page.getByRole('navigation',{name:'Main navigation'}).waitFor();return 'refresh';
 }
 await page.goto(base);
 if(platform)await page.getByRole('button',{name:'Platform admin',exact:true}).click();
 await page.getByRole('button',{name:'Fill demo credentials',exact:true}).click();
 await page.getByRole('button',{name:'Continue securely',exact:true}).click();
 await page.getByRole('button',{name:'Verify & open workspace',exact:true}).waitFor();
 await page.getByRole('textbox').fill('246810');
 await page.getByRole('button',{name:'Verify & open workspace',exact:true}).click();
 await page.getByRole('navigation',{name:'Main navigation'}).waitFor();
}
function observe(page){
 page.on('pageerror',e=>result.errors.push(e.message));
 page.on('response',async response=>{
  const url=response.url();
  if(/\/api\/method\/sarathy\.api\.(upload_document|download_document)/.test(url)){
   result.requests.push({path:new URL(url).pathname,status:response.status(),authorization:!!response.request().headers().authorization});
   if(response.status()>=400){const body=(await response.json().catch(()=>null));result.requests[result.requests.length-1].detail=body?.message?.detail??body?.exc_type??'Request failed';}
  }
  if(url.includes('/api/method/sarathy.api.dispatch')){
   const req=response.request(), data=req.postDataJSON();
   result.requests.push({path:data.path,command:data.body?.name,status:response.status(),authorization:!!req.headers().authorization});
   const body=(await response.json().catch(()=>null))?.message;
   if(response.status()>=400)result.requests[result.requests.length-1].detail=body?.detail;
   if(['/auth/verify','/auth/refresh'].includes(data.path)&&body?.accessToken){
    await writeFile(`/tmp/sarathy-web-${body.user.role==='schoolAdmin'?'school':'platform'}-session.json`,JSON.stringify(body),{mode:0o600});
    if(body.user.role==='schoolAdmin')schoolSession=body;
   }
   if(data.path==='/workspace'&&body?.currentUser?.role==='schoolAdmin')schoolWorkspace=body;
  }
 });
}
async function colors(page){return page.evaluate(()=>{
 const get=s=>{const el=document.querySelector(s);if(!el)return null;const c=getComputedStyle(el);return {background:c.backgroundColor,color:c.color,border:c.borderTopColor}};
 return {body:get('body'),card:get('.card'),input:get('input'),thead:get('thead'),modal:get('.modal'),label:get('.field > span'),mapCaption:get('.map-caption')};
});}
try{
 const ctx=await browser.newContext({viewport:{width:1440,height:1000},colorScheme:'dark',acceptDownloads:true});const p=await ctx.newPage();p.setDefaultTimeout(25000);observe(p);
 await p.goto(base);await p.screenshot({path:new URL('frappe-login-dark.png',out).pathname,fullPage:true});
 result.loginColors=await colors(p);
 await login(p);result.checks.push(process.env.SCHOOL_SESSION_FILE?'School administrator restores a live Frappe session':'School administrator signs in through live Frappe password and MFA');
 await p.locator('.connected-map canvas').waitFor({state:'visible'});
 await p.getByText('Loading street map…',{exact:true}).waitFor({state:'hidden'});
 await p.waitForFunction(()=>document.querySelectorAll('.sarathy-stop').length>0);
 await p.waitForTimeout(5000);
 result.map={canvas:await p.locator('.connected-map canvas').boundingBox(),stops:await p.locator('.sarathy-stop').count(),dark:await p.locator('.connected-map.theme-dark').count(),errors:await p.locator('.map-error').allTextContents()};
 assert(result.map.canvas.width>300&&result.map.canvas.height>250);assert(result.map.dark===1);assert.equal(result.map.errors.length,0);
 await p.screenshot({path:new URL('frappe-school-dashboard-dark.png',out).pathname,fullPage:true});result.dashboardColors=await colors(p);
 result.checks.push('Visible MapLibre canvas renders actual dark OpenStreetMap streets and stop markers');
 const nav=p.getByRole('navigation',{name:'Main navigation'});const go=name=>nav.getByRole('button',{name,exact:true}).click();
 if(!process.env.PAGES_ONLY){
 await go('Fleet & Vehicles');
 if(!await p.getByText(reg,{exact:true}).count()){
  await p.getByRole('button',{name:'Register vehicle',exact:true}).click();let dialog=p.getByRole('dialog');
  for(const [label,value]of Object.entries({'Registration number':reg,'Manufacturer':'Fictional QA','Model':'Browser verification draft','Chassis number':'FICTIONAL-WEB-QA-CHASSIS','Engine number':'FICTIONAL-WEB-QA-ENGINE'}))await dialog.getByLabel(label,{exact:true}).fill(value);
  result.modalColors=await colors(p);await p.screenshot({path:new URL('frappe-vehicle-modal-dark.png',out).pathname,fullPage:true});
  await dialog.getByRole('button',{name:'Save draft & close',exact:true}).click();await dialog.waitFor({state:'hidden'});await p.getByText(reg,{exact:true}).waitFor();
  result.checks.push('Vehicle registration saves a real draft on Frappe');
 }
 await p.reload();await nav.waitFor();await go('Fleet & Vehicles');await p.getByText(reg,{exact:true}).waitFor();
 result.checks.push('Vehicle draft survives a full browser reload and session refresh');
 const row=p.getByRole('row').filter({has:p.getByText(reg,{exact:true})});await row.locator('button.record-link').click();let dialog=p.getByRole('dialog');
 await dialog.getByRole('button',{name:/Continue registration|Edit \/ renew documents/}).click();dialog=p.getByRole('dialog');
 if(await dialog.getByLabel('Registration number',{exact:true}).count())await dialog.getByRole('button',{name:'Continue',exact:true}).click();
 const editors=dialog.locator('.doc-editor');assert(await editors.count()>=(schoolWorkspace.school.mandatoryDocumentTypes?.length??0),'All required document slots must survive saving and reopening a draft');
 if(!schoolWorkspace?.documents?.some(d=>d.vehicleId===schoolWorkspace.vehicles.find(v=>v.registration===reg)?.id&&d.downloadUrl)){
  const doc=editors.first();await doc.getByLabel('Document number',{exact:true}).fill('WEB-QA-REG-261204');await doc.getByLabel('Expiry date',{exact:true}).fill('2030-12-31');await doc.locator('input[type=file]').setInputFiles({name:'fictional-web-qa.png',mimeType:'image/png',buffer:fileBytes});
  await dialog.getByRole('button',{name:'Save draft & close',exact:true}).click();await dialog.waitFor({state:'hidden'});
  result.checks.push('Actual PNG bytes upload through authenticated Frappe multipart method');
 }else await p.keyboard.press('Escape');
 await p.reload();await nav.waitFor();await go('Fleet & Vehicles');await p.getByRole('row').filter({has:p.getByText(reg,{exact:true})}).locator('button.record-link').click();dialog=p.getByRole('dialog');
 await dialog.getByRole('button',{name:'Download',exact:true}).first().waitFor();const waitDownload=p.waitForEvent('download');await dialog.getByRole('button',{name:'Download',exact:true}).first().click();const download=await waitDownload;const downloaded=await readFile(await download.path());assert.deepEqual(downloaded,fileBytes);result.checks.push('Uploaded private PNG survives reload and UI download returns identical bytes');
 const vehicle=schoolWorkspace.vehicles.find(v=>v.registration===reg);const doc=schoolWorkspace.documents.find(d=>d.vehicleId===vehicle.id&&d.downloadUrl);assert(doc);
 result.persisted={vehicleId:vehicle.id,registration:reg,documentId:doc.id,documentVersion:doc.version};
 const unauthed=await p.request.get(`${api}/api/method/sarathy.api.download_document?document_id=${encodeURIComponent(doc.id)}`);assert.equal(unauthed.status(),401);result.checks.push('Anonymous private-document download is denied (401)');
 await p.keyboard.press('Escape');
 }
 const labels=await nav.locator('button > span').allTextContents();
 for(const width of [1440,390]){await p.setViewportSize({width,height:1000});for(const label of labels){if(width===390)await p.getByRole('button',{name:'Open navigation',exact:true}).click();await nav.getByRole('button',{name:label==='Approvals & Review'?new RegExp('^Approvals & Review'):label,exact:label!=='Approvals & Review'}).click();await p.waitForFunction(name=>document.querySelector('.breadcrumbs > span:last-child')?.textContent===name,label);if(width===390){await p.locator('.nav-scrim').waitFor({state:'hidden'});await p.waitForTimeout(220);}assert.equal(await p.evaluate(()=>document.documentElement.scrollWidth>innerWidth+1),false,`${label} overflow at ${width}`);result.pages.push({role:'schoolAdmin',page:label,width});}await p.screenshot({path:new URL(`frappe-school-${width}-dark.png`,out).pathname,fullPage:true});}
 await ctx.close();
 const platform=await browser.newContext({viewport:{width:1440,height:1000},colorScheme:'dark'});const q=await platform.newPage();q.setDefaultTimeout(25000);observe(q);let platformSession;
 q.on('response',async r=>{if(r.url().includes('/api/method/sarathy.api.dispatch')){const d=r.request().postDataJSON();if(['/auth/verify','/auth/refresh'].includes(d.path))platformSession=(await r.json()).message;}});
 await login(q,true);result.checks.push(process.env.PLATFORM_SESSION_FILE?'Platform administrator restores a live Frappe session':'Platform administrator signs in through live Frappe password and MFA');
 if(result.persisted){
 const forbidden=await q.request.get(`${api}/api/method/sarathy.api.download_document?document_id=${encodeURIComponent(result.persisted.documentId)}`,{headers:{Authorization:`Bearer ${platformSession.accessToken}`}});assert.equal(forbidden.status(),403);result.checks.push('Platform role cannot bypass school-only private-document permissions (403)');
 }
 const pnav=q.getByRole('navigation',{name:'Main navigation'});const plabels=await pnav.locator('button > span').allTextContents();
 for(const width of [1440,390]){await q.setViewportSize({width,height:1000});for(const label of plabels){if(width===390)await q.getByRole('button',{name:'Open navigation',exact:true}).click();await pnav.getByRole('button',{name:label==='Approvals & Review'?new RegExp('^Approvals & Review'):label,exact:label!=='Approvals & Review'}).click();await q.waitForFunction(name=>document.querySelector('.breadcrumbs > span:last-child')?.textContent===name,label);if(width===390){await q.locator('.nav-scrim').waitFor({state:'hidden'});await q.waitForTimeout(220);}assert.equal(await q.evaluate(()=>document.documentElement.scrollWidth>innerWidth+1),false,`platform ${label} overflow at ${width}`);result.pages.push({role:'superAdmin',page:label,width});}await q.screenshot({path:new URL(`frappe-platform-${width}-dark.png`,out).pathname,fullPage:true});}
 await platform.close();
 assert.deepEqual(result.errors,[]);
 assert(result.requests.filter(r=>/^\/auth\/(login|verify|refresh)/.test(r.path)).every(r=>r.authorization===false));
 assert(result.requests.filter(r=>r.path==='/commands'||r.path==='/workspace').every(r=>r.authorization===true));
 result.checks.push('Public authentication never sends Bearer; workspace and mutations use authenticated requests');
 const light=await browser.newPage({viewport:{width:1440,height:1000},colorScheme:'light'});await light.goto(base);result.lightColors=await colors(light);await light.screenshot({path:new URL('frappe-login-light.png',out).pathname,fullPage:true});await light.close();
 result.ok=true;
}catch(error){result.failure=String(error);result.visibleErrors=[];for(const context of browser.contexts())for(const page of context.pages())result.visibleErrors.push(...await page.locator('.form-error,[role=alert],.connection-login-error').allTextContents().catch(()=>[]));console.error(error);process.exitCode=1;}
finally{await writeFile(new URL(process.env.PAGES_ONLY?'frappe-web-pages-check.json':'frappe-web-check.json',out),JSON.stringify(result,null,2));console.log(JSON.stringify(result,null,2));await browser.close();}
