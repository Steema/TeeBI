const assert=require('node:assert/strict');
const {chromium}=require('playwright');
(async()=>{
 const browser=await chromium.launch({channel:'chrome',headless:true});
 try {
 const page=await browser.newPage({viewport:{width:1160,height:770}});
 if(process.env.LOCAL_DRILL){
  const root=process.env.LOCAL_DRILL==='1'?require('path').resolve(__dirname,'../../../web'):process.env.LOCAL_DRILL;
  await page.route('**/layout-drill.js*',route=>route.fulfill({path:require('path').join(root,'layout-drill.js')}));
  await page.route('**/teechart-5.0.1.js',route=>route.fulfill({path:require.resolve('teechart.js').replace(/[^/\\]+$/, 'teechart.js')}));
 }
 page.setDefaultTimeout(7500);
 page.on('pageerror',e=>console.log('pageerror',e.message));
 page.on('console',m=>{if(['warning','error'].includes(m.type())) console.log(m.text().slice(0,170))});
 for(const sample of ['Eurostat','AdventureWorksDW']){
  await page.setViewportSize({width:1160,height:770});
  const euro=sample==='Eurostat';
  await page.goto('data:text/html,previous');
  await page.goto('https://berneda.com/layout.php?sample='+sample+'&lang=ca');
  const panel=page.locator('.drill-ready .drill-panel');
  await panel.waitFor();
  const total=panel.locator('.drill-total');
  console.log(sample,await total.innerText());
  const chart=page.frameLocator('[data-id="chart"] iframe');
  await chart.locator('svg').waitFor();
  const shapes=chart.locator('[id^="Series_"][style*="pointer"]');
  await shapes.first().waitFor({state:'attached'});
  assert.equal(await shapes.count(),euro?45:10);
  await shapes.filter({hasText:euro?/Spain · 2024/:/Bikes · 2013/}).first().click();
  assert.match(await total.innerText(),euro?/Spain.*2024/:/Bikes.*2013/);
  assert.match(await total.innerText(),euro?/505\.085\.423/:/15\.359\.502,36/);
  const engine=panel.locator('.drill-nav select');
  assert.equal(await engine.inputValue(),'teechart');
  const canvas=panel.locator('canvas');
  async function checkCanvas(){
   await canvas.waitFor();
   await page.waitForFunction(()=>{
    const c=document.querySelector('.drill-ready canvas');
    return c?.height>=230 && c.getContext('2d').getImageData(0,0,c.width,c.height).data.some((v,i)=>i%4===3 && v>0);
   });
  }
  await checkCanvas();
  const hit=await canvas.evaluate(c=>{
   const ctx=c.getContext('2d'), pixels=ctx.getImageData(0,0,c.width,c.height).data;
   for(let y=c.height-40;y>20;y-=2)
    for(let x=10;x<c.width-10;x+=2){
     const i=(y*c.width+x)*4, rgb=pixels.slice(i,i+3);
     if(Math.max(...rgb)-Math.min(...rgb)>90 && pixels[i+3]>200)
      return {x:x*c.clientWidth/c.width,y:y*c.clientHeight/c.height};
    }
  });
  assert.ok(hit,'Missing active TeeChart bar');
  await canvas.click({position:hit});
  assert.match(await total.innerText(),/Q[1-4]/);
  await panel.locator('.drill-nav button').first().click();
  await engine.selectOption('line');
  await checkCanvas();
  await engine.selectOption('html');
  const columns=panel.locator('.drill-column');
  assert.equal(await columns.count(),4);
  const activeBars=panel.locator('.drill-column button:not(.muted-series)');
  assert.ok(await activeBars.first().evaluate(b=>parseFloat(getComputedStyle(b,'::after').height)>0));
  const amounts=await activeBars.evaluateAll(bars=>bars.map(b=>b.title.split(' · ').pop()));
  assert.deepEqual(amounts,await panel.locator('.drill-body > .drill-list .drill-row strong').allTextContents());
  const original=await total.innerText();
  await panel.locator('.drill-key button[aria-pressed=false]').first().click();
  assert.notEqual(await total.innerText(),original);
  assert.match(await total.innerText(),euro?/2024/:/2013/);
  assert.ok(await chart.locator('[data-drill-series][style*="opacity: 0.32"]').count()>0);
  await panel.locator('.drill-nav button').first().click();
  assert.equal(await total.innerText(),original);
  await columns.first().locator('button:not(.muted-series)').click();
  assert.equal(await columns.count(),3);
  assert.match(await total.innerText(),/Q1/);
  await panel.locator('.drill-nav button').first().click();
  await engine.selectOption('teechart');
  await checkCanvas();
  const number=async item=>Number((await item.innerText()).replaceAll('.','').replace(',','.'));
  async function checkBreakdown(){
   const amounts=await Promise.all((await panel.locator('.drill-body > .drill-list .drill-row strong').all()).map(number));
   assert.ok(Math.abs(amounts.reduce((a,b)=>a+b,0)-await number(total.locator('strong')))<=amounts.length*0.005+0.005);
  }
  await checkBreakdown();
  await panel.locator('.drill-body > .drill-list button.drill-row').first().click();
  assert.equal(await panel.locator('.drill-body > .drill-list .drill-row').count(),3);
  await checkBreakdown();
  if(!euro){
   await panel.locator('.drill-body > .drill-list button.drill-row').first().click();
   assert.ok(await panel.locator('.drill-body > .drill-list .drill-row').count()>3);
   await checkBreakdown();
   await panel.locator('.drill-nav button').first().click();
  }
  await panel.locator('.drill-nav button').nth(1).click();
  await panel.locator('.drill-nav button').last().click();
  await page.locator('.show-grid .drill-matrix').waitFor();
  await panel.locator('.drill-matrix button').first().click();
  await panel.locator('.drill-nav button').first().click();
  await page.setViewportSize({width:390,height:810});
  await panel.locator('.drill-body > .drill-list .drill-row').first().click();
  await panel.locator('.drill-nav button').nth(1).click();
  await page.locator('select[data-layout-data-node]').selectOption(euro?'ES':'1');
  await page.waitForFunction(expected=>document.querySelector('.drill-ready .drill-total strong')?.textContent.replace(/\D/g,'').startsWith(expected),euro?'4129974007':'3649866');
  console.log('filter',await total.innerText());
  await page.locator('select[data-layout-data-node]').selectOption('');
  await page.waitForFunction(expected=>document.querySelector('.drill-ready .drill-total strong')?.textContent.replace(/\D/g,'').startsWith(expected),euro?'16611201265':'29358677');
  await shapes.filter({hasText:euro?/Germany · 2024/:/Bikes · 2013/}).first().waitFor();
  await shapes.filter({hasText:euro?/Germany · 2024/:/Bikes · 2013/}).first().click();
  assert.match(await total.innerText(),euro?/Germany.*2024/:/Bikes.*2013/);
  if (!euro) {
   const territory=panel.locator('.drill-dimension button');
   await territory.first().waitFor();
   const values=await Promise.all((await territory.locator('strong').all()).map(number));
   assert.ok(Math.abs(values.reduce((a,b)=>a+b,0)-15359502.36)<0.06);
   const expected=await territory.first().locator('strong').innerText();
   await territory.first().click();
   await page.waitForFunction(value=>document.querySelector('.drill-ready .drill-total strong')?.textContent===value,expected);
   assert.match(await total.innerText(),/Bikes.*2013/);
  }
  await page.goBack({waitUntil:'commit'});
  assert.equal(page.url(),'data:text/html,previous');
 }
 } finally {await browser.close()}
})().catch(err=>{console.error(err.stack);process.exitCode=1});

