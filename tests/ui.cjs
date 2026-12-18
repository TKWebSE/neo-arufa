const {chromium}=require('playwright-core')
const assert=require('node:assert/strict')
const {pathToFileURL}=require('node:url')
const path=require('node:path')
;(async()=>{
 const browser=await chromium.launch({channel:'chrome'})
 try{
 const p=await browser.newPage({viewport:{width:360,height:800}})
 p.setDefaultTimeout(4000)
 p.on('pageerror',console.error)
 p.on('console',msg=>{if(msg.type()==='error')console.error(msg.text())})
 await p.addInitScript(()=>{
  const d={log:{},setup:false,enabled:false,time:'22:00'}
  window.Android={post:s=>{
   const m=JSON.parse(s)
   if(m.op==='save')Object.assign(d,{setup:true,enabled:m.enabled,time:m.time})
   if(m.op==='answer'){
    if(m.value===null)delete d.log[m.date]
    else d.log[m.date]=m.value
   }
   window.receive({...d,saved:m.op==='save'})
  }}
 })
 await p.clock.install({time:new Date(2026,11,31,23,50,0)})
 await p.goto(pathToFileURL(path.resolve('web/index.html')).href)
 await p.click('#enabled')
 await p.fill('#time','20:45')
 await p.click('#save')
 await p.click('#today')
 await p.click('#yes')
 assert.equal(await p.innerText('#num'),'1')
 await p.click('[aria-current]')
 await p.click('#no')
 assert.equal(await p.innerText('#num'),'0')
 assert.match(await p.innerText('#rate'),/0%/)
 await p.click('#today')
 await p.click('#clear')
 assert.match(await p.innerText('#rate'),/—/)
 await p.click('#forward')
 assert.equal(await p.locator('#grid button:enabled').count(),0)
 await p.click('#prev')
 await p.click('#settings')
 assert.equal(await p.inputValue('#time'),'20:45')
 await p.click('#back')
 await p.evaluate(()=>{
  let log={}
  for(let i=0;i<35;i++)log[shift(day(),-i)]=true
  window.receive({log,setup:true})
 })
 assert.match(await p.innerText('#next'),/56/)
 await p.evaluate(()=>scrollTo(0,0))
 if(process.env.PREVIEW)await p.screenshot({path:process.env.PREVIEW,fullPage:true})
 await p.clock.fastForward(660000)
 assert.equal(await p.innerText('#month'),'2027年 01月')
 assert.equal(await p.locator('[aria-current]').count(),1)
 await p.click('#prev')
 await p.clock.fastForward(32*86400000)
 assert.equal(await p.innerText('#month'),'2026年 12月')
 console.log('UI smoke passed')
 }finally{await browser.close()}
})()
