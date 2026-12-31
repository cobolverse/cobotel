// SPDX-License-Identifier: MIT
import {run} from './engine/src/tables.js';
import {machine} from './scene.js';

const $=id=>document.getElementById(id);
const canvas=document.querySelector('canvas');
const reduced=matchMedia('(prefers-reduced-motion: reduce)');
const controls=document.querySelectorAll('input');
const hex=bytes=>[...new Uint8Array(bytes)].map(x=>x.toString(16).padStart(2,'0')).join('');
let fixtures, programs, engine, job=0, step=0, selected=0, timer, state, packets=[], download;
const text=(id,s)=>$(id).textContent=s;

async function read(path) {
  const r=await fetch(path,{cache:'no-store',redirect:'error'});
  if(!r.ok) throw Error('Missing '+path);
  const bytes=await r.arrayBuffer();
  if (bytes.byteLength>4194304) throw Error('Oversize '+path);
  return bytes;
}
function validate(data) {
  for(let n=0;n<=2;n++) for(let fault=0;fault<2;fault++) for(let on=0;on<2;on++){
    const f=data[''+n+fault+on];
    const labels=['READ','POST'].slice(0,n);
    const ops=['INIT','START BATCH',...labels.flatMap(l=>['START '+l,'END '+l]),'END BATCH','FLUSH','STOP'];
    if(f.program!=='job-'+n+'-'+fault+'.cbl'||f.steps.length!==ops.length)throw Error('Program mismatch');
    const ids={};
    for(const [i,r] of f.steps.entries()){
      const m=compute(0,on*100,n,i+1);
      if(r.op!==ops[i]||r.depth!==m.ACTIVE_N||r.queue!==m.CARDS_N||
          (r.depth ? !/^00-[0-9a-f]{32}-[0-9a-f]{16}-0[01]$/.test(r.context)||+r.context.at(-1)!==on : r.context!==''))
        throw Error('Invalid step '+i);
      if(r.op.startsWith('START'))ids[r.op.split(' ')[1]]=r.context;
    }
    if(!on){if(f.raw!=='')throw Error('Unsampled export');continue}
    const spans=extract(f.raw);
    if(spans.length!==n+1)throw Error('Packet count');
    const root=spans.at(-1);
    spans.forEach((s,i)=>{
      if(s.name!==[...labels,'BATCH'][i]||s.traceId!==root.traceId||
         ids[s.name]!=='00-'+s.traceId+'-'+s.spanId+'-01'||
         s.parentSpanId!==(i<n?root.spanId:undefined)||
         s.status.code!==(fault&&i===Math.max(0,n-1)?2:1)||
         ![s.startTimeUnixNano,s.endTimeUnixNano].every(t=>typeof t==='string'&&/^\d{19}$/.test(t)))
        throw Error('Invalid packet '+i);
    });
  }
}
function extract(raw){return JSON.parse(raw).resourceSpans[0].scopeSpans[0].spans}
function compute(index,rate,count,cursor){
  const {L,RUN}=state;
  Object.assign(L,{JOB_NO:index,RATE_PCT:rate,CHILDREN_N:count,CURSOR_N:cursor});
  RUN();
  return L;
}
function stop(){clearInterval(timer);timer=undefined}
function render(){
  const n=+document.querySelector('input[name=count]:checked').value;
  const error=+$('fault').checked;
  const m=compute(job,+$('rate').value,n,step);
  const f=fixtures[''+n+error+m.IS_ON], row=f.steps[step-1];
  for(const c of controls)c.disabled=step>0;
  text('job','#'+String(job).padStart(2,'0'));text('pct',$('rate').value+'%');
  text('decision',m.IS_ON?'SAMPLED':'CONTEXT ONLY');
  text('stepcount',step+' / '+f.steps.length);
  text('op',row?.op||'Ready');
  text('active',row?.context||'No active span');
  text('depth',m.ACTIVE_N);text('queue',m.CARDS_N);text('sent',m.SENT_N);
  const complete=step===f.steps.length;
  if(complete||reduced.matches)stop();
  $('start').disabled=complete||Boolean(timer)||reduced.matches&&step>0;
  text('start',step&&!reduced.matches?'Resume':'Start job');
  $('step').disabled=complete;
  $('pause').disabled=!timer;
  $('packets').replaceChildren();
  $('detail').replaceChildren();
  packets=m.SENT_N?extract(f.raw):[];
  text('packets',packets.length?'':m.IS_ON?'Packets appear at FLUSH.':'Unsampled job. No export.');
  packets.forEach((span,i)=>{
    const button=document.createElement('button');
    button.textContent=(i+1)+' · '+span.name+(span.status.code===2?' · ERROR':' · OK');
    button.setAttribute('aria-pressed',String(i===selected));
    button.onclick=()=>pick(i,true);
    $('packets').append(button);
  });
  if(packets.length){
    const span=packets[selected];
    const ctx=f.steps.find(r=>r.op==='START '+span.name).context;
    for(const [key,val] of Object.entries({Span:span.spanId,Parent:span.parentSpanId||'Local root',
      Trace:span.traceId,Traceparent:ctx,'Start ns':span.startTimeUnixNano,'End ns':span.endTimeUnixNano,
      Status:span.status.code===2?'2 · Error':'1 · OK'})){
      const dt=document.createElement('dt'),dd=document.createElement('dd');
      dt.textContent=key;dd.textContent=val;$('detail').append(dt,dd);
    }
  } else text('detail','Select a packet after FLUSH to inspect its IDs and times.');
  if(download)URL.revokeObjectURL(download);
  $('download').hidden=!packets.length;
  text('json',packets.length?f.raw:'No exported JSON.');
  if(packets.length)$('download').href=download=URL.createObjectURL(new Blob([f.raw],{type:'application/json'}));
  $('source').download=f.program;$('source').href=programs[f.program];
  text('compile','cobc -x -static -Wall -Werror -I src/copy -o job '+f.program+' build/libcobotel.a -lcurl\n'+
    'OTEL_SERVICE_NAME=ledger OTEL_TRACES_EXPORTER=console OTEL_TRACES_SAMPLER=parentbased_always_'+
    (m.IS_ON?'on':'off')+' ./job');
  engine?.({step,stack:m.ACTIVE_N,queued:m.CARDS_N,sent:m.SENT_N,selected,error:error?Math.max(0,n-1):-1});
}
function pick(i,focus=false){
  if(!packets[i])return;
  selected=i;render();
  if(focus)$('packets').children[i].focus();
}
function advance(){step++;render()}
$('step').onclick=()=>{stop();advance()};
$('start').onclick=()=>{if(!reduced.matches)timer=setInterval(advance,1150);advance()};
$('pause').onclick=()=>{stop();render()};
$('reset').onclick=()=>{stop();if(step)job=(job+1)%100;step=selected=0;render()};
controls.forEach(c=>c.oninput=render);
reduced.onchange=()=>{stop();if(fixtures)render()};
function fallback(){
  engine=null;canvas.hidden=true;$('fallback').hidden=false;text('mode','TEXT');window.sceneReady=false;
}
canvas.addEventListener('webglcontextlost',e=>{e.preventDefault();fallback()});
async function load(){
  $('error').hidden=true;
  try {
    const decode=data=>new TextDecoder('utf-8',{fatal:true}).decode(data);
    const manifest=JSON.parse(decode(await read('manifest.json')));
    if(manifest.schema!==1||manifest.project!=='cobotel'||manifest.synthetic!==true||
      !/^[0-9a-f]{40}$/.test(manifest.producer)||manifest.assets.length!==7)throw Error('Invalid manifest');
    const files=new Map();
    let total=0;
    for(const {path,bytes,sha256} of manifest.assets){
      if(!/^(sessions\.json|job-[012]-[01]\.cbl\.txt)$/.test(path)||files.has(path)||
        !Number.isSafeInteger(bytes)||bytes<1||(total+=bytes)>4194304)throw Error('Invalid asset path or size');
      const data=await read(path);
      if(data.byteLength!==bytes||hex(await crypto.subtle.digest('SHA-256',data))!==sha256)
        throw Error('Integrity error in '+path);
      files.set(path,decode(data));
    }
    state=run(decode(await read('MACHINE.cob')),{},'MACHINE.cob');
    fixtures=JSON.parse(files.get('sessions.json'));validate(fixtures);
    programs={};
    for(const [path,data] of files)if(path.endsWith('.txt'))
      programs[path.slice(0,-4)]=URL.createObjectURL(new Blob([data],{type:'text/plain'}));
    text('revision',manifest.producer.slice(0,9));
    $('revision').href='https://github.com/cobolverse/cobotel/commit/'+manifest.producer;
    $('desk').hidden=false;render();
  } catch(e) {
    stop();fixtures=null;$('desk').hidden=true;$('error').hidden=false;
    $('error').querySelector('span').textContent='Could not verify fixtures. '+e.message;
    return;
  }
  try{
    engine=await machine(canvas,pick);
    $('fallback').hidden=true;text('mode','3D');render();window.sceneReady=true;
  }catch(e){console.warn('3D unavailable',e);fallback()}
}
$('retry').onclick=load;
load();
