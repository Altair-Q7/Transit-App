import {chromium} from 'playwright';
import {readFile,writeFile,mkdir} from 'node:fs/promises';
import {fileURLToPath} from 'node:url';
import path from 'node:path';
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const source=await readFile(path.join(root,'shared/brand/sarathy-mark.svg'),'utf8');
const inner=source.replace(/<svg[^>]*>/,'').replace(/<\/svg>\s*$/,'');
const launcher=`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><rect width="512" height="512" rx="96" fill="#1F1F1F"/><g transform="translate(76 42) scale(3.75)">${inner}</g></svg>`;
const browser=await chromium.launch({executablePath:process.env.CHROME_EXECUTABLE||'/opt/brave-bin/brave',headless:true,args:['--no-sandbox']});
try{
 const page=await browser.newPage();
 async function render(svg,width,height,output){
  const data=await page.evaluate(async({svg,width,height})=>{
   const picture=new Image();picture.src='data:image/svg+xml;base64,'+btoa(svg);
   await picture.decode();const canvas=document.createElement('canvas');canvas.width=width;canvas.height=height;
   const context=canvas.getContext('2d');context.drawImage(picture,0,0,width,height);return canvas.toDataURL('image/png').split(',')[1];
  },{svg,width,height});
  await mkdir(path.dirname(output),{recursive:true});await writeFile(output,Buffer.from(data,'base64'));
 }
 await render(source,384,448,path.join(root,'shared/brand/sarathy-mark.png'));
 await render(launcher,512,512,path.join(root,'shared/brand/launcher.png'));
 for(const [density,size] of [['mdpi',48],['hdpi',72],['xhdpi',96],['xxhdpi',144],['xxxhdpi',192]]){
  await render(launcher,size,size,path.join(root,`mobile/android/app/src/main/res/mipmap-${density}/ic_launcher.png`));
 }
 console.log('Rendered local vector mark and Android launcher assets.');
}finally{await browser.close();}
