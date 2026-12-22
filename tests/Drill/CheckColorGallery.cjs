const {chromium}=require('playwright'),assert=require('node:assert/strict');
(async()=>{
 const b=await chromium.launch({channel:'chrome'});
 try{
 const page=await b.newPage({viewport:{width:1280,height:840}});
 page.setDefaultTimeout(4000);
 const errors=[];
 page.on('pageerror',e=>errors.push(e.message));
 page.on('requestfailed',r=>errors.push(r.url()));
 await page.goto(require('url').pathToFileURL(require('path').resolve('ColorGallery/index.html')).href);
 assert.equal(await page.locator('article').count(),91);
 for(const f of ['VCL','FMX']){
 await page.selectOption('#platform',f);
 await page.selectOption('#filter','Depèn del tema');
 assert.equal(await page.locator('article').count(),3);
 await page.selectOption('#filter','Modifica la propietat');
 assert.equal(await page.locator('article').count(),2);
 await page.selectOption('#filter','');
 for(const key of ['trisurface','equalizer','slope']){
  await page.fill('#query',key);
  assert.equal(await page.locator('article img').count(),2);
  assert.doesNotMatch(await page.locator('article').innerText(),/alternatiu|Incidència|Redibuix/);
  await page.locator('article img').evaluateAll(imgs=>Promise.all(imgs.map(img=>img.decode())));
 }
 await page.locator('article').click();
 await page.selectOption('#mode','3');
 assert.equal(await page.locator('dialog img').count(),2);
 await page.locator('dialog img').evaluateAll(imgs=>Promise.all(imgs.map(img=>img.decode())));
 await page.click('#close');
 await page.fill('#query','bar');
 await page.locator('article').filter({has:page.getByRole('heading',{name:'Bar',exact:true})}).click();
 for(let m=0;m<13;m++){
 await page.selectOption('#mode',String(m));
 await page.locator('dialog img').evaluateAll(imgs=>Promise.all(imgs.map(img=>img.decode())));
 }
 await page.click('#close');
 await page.fill('#query','');
 await page.click('#toggle');
 assert.equal(await page.locator('tbody tr').count(),91);
 await page.locator('tbody tr').first().click();
 await page.click('#next');
 await page.click('#close');
 await page.click('#toggle');
 console.log(f,await page.locator('#stats').innerText());
 }
 await page.selectOption('#platform','VCL');
 await page.selectOption('#sort',{index:1});
 await page.waitForTimeout(300);
 await page.screenshot({path:'dcu/Color/desktop.png'});
 await page.setViewportSize({width:390,height:820});
 assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=390));
 assert.deepEqual(errors,[]);
 }finally{await b.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
