const test=require('node:test'),assert=require('node:assert/strict')
const {stats,shift,level}=require('../web/core')
test('未回答と訂正',()=>{
 const log={'2026-12-01':true,'2026-12-02':true,'2026-12-04':true}
 const read=()=>stats(log,'2026-12-04','2026-12')
 assert.deepEqual(read(),{current:1,best:2,count:3,rate:'100%'})
 log['2026-12-03']=true
 assert.equal(read().current,4)
 log['2026-12-03']=false
 assert.deepEqual(read(),{current:1,best:2,count:4,rate:'75%'})
})
test('暦日と未回答',()=>{
 assert.equal(shift('2024-03-01',-1),'2024-02-29')
 const log={'2025-12-31':true,'2026-01-01':true}
 assert.equal(stats(log,'2026-01-02','2026-01').current,2)
 assert.equal(stats(log,'2026-01-03','2026-02').current,0)
 assert.equal(stats(log,'2026-01-03','2026-02').rate,'—')
 log['2026-01-02']=false
 assert.equal(stats(log,'2026-01-02','2026-01').current,0)
})
test('覚醒日',()=>{
 for(const n of [30,91,121,365]){
  assert.equal(level(n-1).left,1)
  assert.notEqual(level(n-1).name,level(n).name)
  assert.equal(level(n+1).name,level(n).name)
 }
 assert.equal(level(35).left,56)
 assert.equal(level(365).left,0)
})
