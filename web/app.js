const $=id=>document.getElementById(id)
let data,month=day().slice(0,7),selected
function send(op,extra={}){
 const message={op,...extra}
 if(window.Android)Android.post(JSON.stringify(message))
 else window.webkit.messageHandlers.neo.postMessage(message)
}
let liveMonth=month
function render(){
 const current=day().slice(0,7)
 if(month===liveMonth)month=current
 liveMonth=current
 const today=day(),log=data.log,s=stats(log,today,month),tier=level(s.current)
 $('num').textContent=s.current
 $('best').textContent='自己最高記録　'+s.best+' 日'
 $('title').textContent=tier.name
 $('line').textContent=tier.line
 $('next').textContent=tier.left?'次の覚醒まで あと '+tier.left+' 日':''
 $('count').textContent='回答 '+s.count+' 日'
 $('rate').textContent='達成率　'+s.rate
 $('month').textContent=month.replace('-','年 ')+'月'
 const grid=$('grid')
 grid.replaceChildren()
 for(const ch of '日月火水木金土'){
  const el=document.createElement('span');el.textContent=ch;grid.append(el)
 }
 const start=month+'-01'
 for(let i=0;i<new Date(start+'T12:00:00').getDay();i++)grid.append(document.createElement('div'))
 for(let k=start;k.startsWith(month);k=shift(k,1)){
  const btn=document.createElement('button'),circle=document.createElement('i')
  btn.disabled=k>today
  btn.setAttribute('aria-label',k+' '+(btn.disabled?'未来':statusOf(k)))
  if(k===today)btn.setAttribute('aria-current','date')
  circle.className=btn.disabled?'':log[k]===undefined?'empty':log[k]?'win':'loss'
  circle.textContent=Number(k.slice(-2))
  btn.append(circle);btn.onclick=()=>edit(k);grid.append(btn)
 }
}
function statusOf(k){return data.log[k]===undefined?'未回答':data.log[k]?'成功':'失敗'}
function edit(k){
 selected=k
 $('date').textContent=k
 $('state').textContent='現在の記録　'+statusOf(k)
 $('clear').hidden=data.log[k]===undefined
 $('edit').showModal()
}
function prefs(show){
 $('prefs').hidden=!show
 $('home').hidden=$('settings').hidden=show
 $('back').hidden=!data.setup
 $('intro').textContent=data.setup?'設定':'NEO α を始める'
 $('enabled').checked=data.enabled
 $('time').value=data.time
 window.scrollTo(0,0)
}
window.receive=d=>{
 const first=!data
 data=d
 $('error').textContent=d.error||''
 $('permission').textContent=d.allowed?'通知を許可済み':'通知が届かない場合は端末の設定から許可してください。'
 if(first||d.saved)prefs(!d.setup)
 render()
 if(d.open&&d.open<=day()){prefs(false);month=d.open.slice(0,7);render();edit(d.open)}
}
$('settings').onclick=()=>prefs(true)
$('back').onclick=()=>prefs(false)
$('system').onclick=()=>send('system')
$('save').onclick=()=>{if($('time').reportValidity())send('save',{enabled:$('enabled').checked,time:$('time').value})}
$('prev').onclick=()=>{month=shift(month+'-01',-1).slice(0,7);render()}
$('forward').onclick=()=>{month=shift(month+'-01',31).slice(0,7);render()}
$('today').onclick=()=>{month=day().slice(0,7);render();edit(day())}
$('cancel').onclick=()=>$('edit').close()
for(const [id,value] of Object.entries({yes:true,no:false,clear:null})){
 $(id).onclick=()=>{$('edit').close();send('answer',{date:selected,value})}
}
function checkDate(){if(data&&!document.hidden)render()}
document.addEventListener('visibilitychange',checkDate)
setInterval(checkDate,60000)
send('load')
