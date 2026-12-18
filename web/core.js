function day(d=new Date()){
 return [d.getFullYear(),d.getMonth()+1,d.getDate()].map(n=>String(n).padStart(2,'0')).join('-')
}
function shift(key,n){
 const d=new Date(key+'T12:00:00')
 d.setDate(d.getDate()+n)
 return day(d)
}
function stats(log,today,month){
 let best=0,run=0,last,count=0,wins=0
 for(const k of Object.keys(log).sort()){
  if(k>today)break
  run=log[k]?(last===shift(k,-1)?run+1:1):0
  best=Math.max(best,run)
  last=k
  if(k.startsWith(month)){ count++; if(log[k])wins++ }
 }
 const current=last===today||last===shift(today,-1)?run:0
 return {current,best,count,rate:count?Math.round(wins*100/count)+'%':'—'}
}
function level(n){
 const tiers=[
 [0,'','今日の一歩から。'],
 [30,'スーパーサイヤ人','そろそろ髪が逆立つ頃だ。'],
 [91,'スーパーサイヤ人2','静電気まで味方についた。'],
 [121,'スーパーサイヤ人3','髪が伸びても、意志は揺れない。'],
 [365,'NEO α','お前が、NEO αだ。']]
 const i=tiers.filter(t=>n>=t[0]).length-1
 return {name:tiers[i][1],line:tiers[i][2],left:tiers[i+1]?.[0]-n||0}
}
if(typeof module!=='undefined')module.exports={stats,level,shift}
