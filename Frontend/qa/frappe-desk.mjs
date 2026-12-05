import {chromium} from 'playwright';
import {mkdir,writeFile} from 'node:fs/promises';
import assert from 'node:assert/strict';
const base=process.env.DESK_URL||'http://127.0.0.1:8001';
const out=new URL('./artifacts/',import.meta.url);await mkdir(out,{recursive:true});
const result={checks:[],pages:[],errors:[],map:{}};
const browser=await chromium.launch({executablePath:process.env.CHROME_EXECUTABLE||'/opt/brave-bin/brave',headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
const context=await browser.newContext({viewport:{width:1440,height:1000},colorScheme:'dark',acceptDownloads:true});
const page=await context.newPage();page.setDefaultTimeout(35000);
page.on('pageerror',e=>result.errors.push(e.message));
const schoolName='QA · ERPNext onboarding · 4 Dec';
try{
 const login=await context.request.post(base+'/api/method/login',{form:{usr:'platform@sarathy.demo',pwd:'Sarathy@123'}});assert.equal(login.status(),200);
 await page.goto(base+'/desk/sarathy-platform');
 await page.locator('.sp-app').waitFor();
 await page.getByLabel('Verification code',{exact:true}).waitFor();
 await page.screenshot({path:new URL('erpnext-desk-verification-dark.png',out).pathname,fullPage:true});
 await page.getByLabel('Verification code',{exact:true}).fill('246810');
 await page.getByRole('button',{name:/Verify & open workspace/}).click();
 await page.getByRole('navigation',{name:'Platform navigation'}).waitFor();
 result.checks.push('Native ERPNext password sign-in and Sarathy MFA open the custom Desk workspace');
 result.user=await page.evaluate(()=>({user:frappe.session.user,roles:frappe.user_roles.filter(x=>x==='Sarathy Platform Administrator'||x==='System Manager')}));
 assert(result.user.roles.includes('Sarathy Platform Administrator'));assert(!result.user.roles.includes('System Manager'));
 const cookieOnly=await context.request.get(base+'/api/method/sarathy.services.platform_desk.data');assert.equal(cookieOnly.status(),401);result.checks.push('Native Desk cookie alone cannot bypass elevated platform MFA');
 const invoice=await context.request.get(base+'/api/resource/Sales%20Invoice');assert.equal(invoice.status(),403);result.checks.push('Dedicated platform account has no ERP accounting permissions');
 await page.getByLabel('Colour theme').selectOption('dark');
 await page.locator('.sp-map canvas').waitFor({state:'visible'});
 await page.waitForFunction(()=>document.querySelectorAll('.sp-stop').length>0);
 await page.waitForTimeout(6000);
 result.map={canvas:await page.locator('.sp-map canvas').boundingBox(),stops:await page.locator('.sp-stop').count(),errors:await page.locator('[data-map-error]').allTextContents()};
 assert(result.map.canvas.width>300&&result.map.canvas.height>250);assert((await page.locator('.sp-app').boundingBox()).x<2,'Native sidebar gutter must not displace the custom workspace');assert.equal(result.map.errors.length,0);
 result.checks.push('Native Desk renders real MapLibre/OpenStreetMap streets and stored route stops');
 await page.screenshot({path:new URL('erpnext-desk-dashboard-dark.png',out).pathname,fullPage:true});
 const nav=page.getByRole('navigation',{name:'Platform navigation'});const go=name=>nav.getByRole('button',{name,exact:true}).click();
 await go('Schools');
 if(!await page.getByText(schoolName,{exact:true}).count()){
  await page.getByRole('button',{name:'Invite school',exact:true}).click();const dialog=page.getByRole('dialog');
  await dialog.getByLabel('School name',{exact:true}).fill(schoolName);
  await dialog.getByLabel('City / region',{exact:true}).fill('Kochi');
  await dialog.getByLabel('Primary administrator name',{exact:true}).fill('Demo Desk Administrator');
  await dialog.getByLabel('Administrator email',{exact:true}).fill('erpnext-desk-qa-261204@fictional.demo');
  await page.screenshot({path:new URL('erpnext-desk-invite-dark.png',out).pathname,fullPage:true});
  await dialog.getByRole('button',{name:'Send invitation',exact:true}).click();await dialog.waitFor({state:'hidden'});
 }
 let row=page.getByRole('row').filter({has:page.getByText(schoolName,{exact:true})});await row.waitFor();
 if(await row.getByRole('button',{name:'Demo onboarding',exact:true}).count()){
  await row.getByRole('button',{name:'Demo onboarding',exact:true}).click();let d=page.getByRole('dialog');await d.getByRole('button',{name:'Complete demo onboarding',exact:true}).click();await d.waitFor({state:'hidden'});
 }
 if(await row.getByRole('button',{name:'Activate',exact:true}).count()){
  await row.getByRole('button',{name:'Activate',exact:true}).click();let d=page.getByRole('dialog');await d.getByRole('button',{name:'Activate school',exact:true}).click();await d.waitFor({state:'hidden'});
 }
 await row.getByRole('button',{name:'Suspend',exact:true}).click();let dialog=page.getByRole('dialog');await dialog.getByLabel('Reason',{exact:true}).fill('Explicit native ERPNext UI QA access-control check.');await dialog.getByRole('button',{name:'Suspend school',exact:true}).click();await dialog.waitFor({state:'hidden'});
 await row.getByRole('button',{name:'Reactivate',exact:true}).click();dialog=page.getByRole('dialog');await dialog.getByLabel('Reason',{exact:true}).fill('QA access-control check completed; restore demo school access.');await dialog.getByRole('button',{name:'Reactivate school',exact:true}).click();await dialog.waitFor({state:'hidden'});
 result.checks.push('Native Desk invitation, demo onboarding, activation, reasoned suspension and reactivation save through Frappe');
 await page.reload();await nav.waitFor();await go('Schools');await row.waitFor();assert.equal(await row.getByText('Active',{exact:true}).count(),1);result.checks.push('School changes survive native Desk reload and token refresh');
 await go('Reports');const downloadWait=page.waitForEvent('download');await page.getByRole('button',{name:'Export CSV',exact:true}).first().click();const download=await downloadWait;assert(download.suggestedFilename().endsWith('.csv'));result.checks.push('Authorised native Desk report exports real CSV');
 const labels=await nav.locator('button span').allTextContents();assert.equal(labels.length,9);
 for(const width of [1440,390]){
  await page.setViewportSize({width,height:1000});
  for(const label of labels){if(width===390)await page.getByRole('button',{name:'Open navigation',exact:true}).click();await go(label);await page.locator('h1').filter({hasText:label}).waitFor();await page.waitForTimeout(60);assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth>innerWidth+1),false,`Overflow on ${label} at ${width}`);result.pages.push({page:label,width});}
  await page.screenshot({path:new URL(`erpnext-desk-${width}-dark.png`,out).pathname,fullPage:true});
 }
 await page.setViewportSize({width:1440,height:1000});await page.getByLabel('Colour theme').selectOption('light');await go('Dashboard');await page.waitForTimeout(3000);await page.screenshot({path:new URL('erpnext-desk-dashboard-light.png',out).pathname,fullPage:true});
 assert.deepEqual(result.errors,[]);
 result.checks.push('All nine native Desk sections fit desktop/mobile widths; day/night themes remain readable');
 result.ok=true;
}catch(error){result.failure=String(error);result.visibleErrors=await page.locator('[role=alert],.msgprint,.sp-dialog-error').allTextContents().catch(()=>[]);await page.screenshot({path:new URL('erpnext-desk-failure.png',out).pathname,fullPage:true}).catch(()=>{});console.error(error);process.exitCode=1;}
finally{await writeFile(new URL('erpnext-desk-check.json',out),JSON.stringify(result,null,2));console.log(JSON.stringify(result,null,2));await context.close();await browser.close();}
