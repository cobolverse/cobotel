// SPDX-License-Identifier: MIT
// TC-PAGE-003 Compare all counters across both COBOL execution paths.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {run} from '../../site/engine/src/tables.js';
const {L,RUN}=run(readFileSync('site/MACHINE.cob','utf8'),{},'MACHINE.cob');
const reference=readFileSync('build/decisions.txt','utf8').trim().split('\n');
let i=0;
for(let job=0;job<100;job++)for(let rate=0;rate<=100;rate++)for(let n=0;n<=2;n++){
  for(let cursor=0;cursor<=5+2*n;cursor++){
    Object.assign(L,{JOB_NO:job,RATE_PCT:rate,CHILDREN_N:n,CURSOR_N:cursor});
    RUN();
    const actual=[L.IS_ON,L.ACTIVE_N,L.CARDS_N,L.SENT_N].join('');
    assert.equal(actual,reference[i++]);
    assert.equal(L.IS_ON,Number((job*37+11)%100<rate));
  }
}
assert.equal(i,reference.length);
console.log(i+' COBOL transitions agree across 30,300 jobs');
