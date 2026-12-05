import {chromium} from 'playwright';
import {mkdir,writeFile} from 'node:fs/promises';
const base=process.env.BASE_URL||'http://127.0.0.1:5173';
const browser=await chromium.launch({executablePath:process.env.CHROME_EXECUTABLE||'/opt/brave-bin/brave',headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
const directory=new URL('./artifacts/',import.meta.url);await mkdir(directory,{recursive:true});
try {
 const page=await browser.newPage({viewport:{width:1440,height:1050}});
 const errors=[],external=[];
 page.on('pageerror',e=>errors.push(e.message));
 page.on('request',r=>{if(/^https?:/.test(r.url())&&new URL(r.url()).origin!==new URL(base).origin)external.push(r.url());});
 await page.goto(base);await page.waitForTimeout(700);
 console.log(await page.locator('body').ariaSnapshot());
 await page.screenshot({path:new URL('web-welcome.png',directory).pathname,fullPage:true});
 console.log('Page errors:',JSON.stringify(errors));console.log('External requests:',JSON.stringify(external));
 await writeFile(new URL('initial-preview.json',directory),JSON.stringify({errors,external},null,2));
}finally{await browser.close();}
