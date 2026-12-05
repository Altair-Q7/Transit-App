import {chromium} from 'playwright';
import {mkdir,writeFile} from 'node:fs/promises';
const base=process.env.BASE_URL||'http://127.0.0.1:5173';
const folder=new URL('./artifacts/',import.meta.url);await mkdir(folder,{recursive:true});
const browser=await chromium.launch({executablePath:process.env.CHROME_EXECUTABLE||'/opt/brave-bin/brave',headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
const errors=[],external=[];
try{
 const page=await browser.newPage({viewport:{width:1440,height:1040}});page.setDefaultTimeout(15000);
 page.on('pageerror',e=>errors.push(e.message));page.on('request',r=>{if(/^https?:/.test(r.url())&&new URL(r.url()).origin!==new URL(base).origin)external.push(r.url());});
 await page.goto(base);await page.getByRole('button',{name:/Fill demo credentials/}).click();await page.getByRole('button',{name:/Continue securely/}).click();
 console.log('OTP',await page.locator('body').ariaSnapshot());
 await page.getByRole('textbox').fill('246810');await page.getByRole('button',{name:/Verify/}).click();
 await page.waitForTimeout(400);
 console.log('DASHBOARD',await page.locator('body').ariaSnapshot());
 await page.screenshot({path:new URL('school-dashboard.png',folder).pathname,fullPage:true});
 await writeFile(new URL('web-first-flow.json',folder),JSON.stringify({errors,external},null,2));console.log('Errors',errors,'External',external);
}catch(e){console.error(e);process.exitCode=1;}finally{await browser.close();}
