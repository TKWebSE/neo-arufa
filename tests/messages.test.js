const test=require('node:test')
const assert=require('node:assert/strict')
const copy=require('../web/notifications.json')
const {level}=require('../web/core')
test('節目前日だけに専用通知文がある',()=>{
 assert.equal(copy.question,'今日も己に勝ったか？')
 assert.ok(copy.default)
 for(let n=0;n<=365;n++)assert.equal(Boolean(copy[n]),level(n).left===1)
})
