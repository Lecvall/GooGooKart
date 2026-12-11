// node capture.mjs adresse fichier.png largeur hauteur   (appelé par generer.sh, qui installe puppeteer-core)
import {createRequire} from 'module';
const puppeteer=createRequire(process.env.MODULES+'/')('puppeteer-core');
const [,,url,fichier,l,h]=process.argv;
const nav=await (puppeteer.default??puppeteer).launch({executablePath:process.env.CHROME,headless:true,
	args:['--no-sandbox','--use-angle=gl-egl','--ignore-gpu-blocklist','--enable-unsafe-swiftshader']});
try{
	const page=await nav.newPage();page.on('pageerror',e=>console.error(e.message));
	await page.setViewport({width:+l,height:+h});await page.goto(url,{waitUntil:'networkidle0'});
	if(url.includes('scene.html'))await page.waitForFunction('window.pret',{timeout:90000});
	await page.screenshot({path:fichier});
}finally{await nav.close()}
