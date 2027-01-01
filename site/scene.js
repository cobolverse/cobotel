// SPDX-License-Identifier: MIT
import {createCast, createEngine, loadSources} from './engine/src/cob3d.js';

// Closed rectangular solids with anticlockwise faces.
function brick(paint) {
  const v = Array.from({length:8}, (_,i) => [1,2,4].map(bit => (i&bit) ? .5 : -.5));
  return [[0,2,3,1],[4,5,7,6],[1,3,7,5],[0,4,6,2],[2,6,7,3],[0,1,5,4]].flatMap(([a,b,c,d]) =>
    [[v[a],v[b],v[c],paint,1],[v[a],v[c],v[d],paint,1]]);
}
function wheel() {
  const triangles = [];
  const point = (i,z) => [Math.cos(i*Math.PI/18),Math.sin(i*Math.PI/18),z];
  for (let i=0;i<36;i++) {
    const a=point(i,0), b=point(i+1,0), c=point(i+1,.1), d=point(i,.1);
    triangles.push([[0,0,.1],d,c,1,1],[a,b,c,1,.7],[c,d,a,1,.7]);
  }
  return triangles;
}
export async function machine(canvas, select) {
  const sources = await loadSources();
  const engine = await createEngine(canvas,{sources,sky:false,ground:false,antialias:true});
  const cast = createCast({1:brick(1),2:wheel(),3:brick(4)},[
    {name:'PANELS',shape:1,cap:150},{name:'REELS',shape:2,cap:24},{name:'LAMPS',shape:3,cap:32}
  ],{forms:true});
  engine.build(cast.passes(sources));
  const ivory=[.83,.75,.56], dark=[.018,.046,.042], steel=[.095,.135,.12],
    red=[.9,.14,.035], green=[.1,1,.32], gold=[1,.49,.08];
  function box(x,y,z,w,h,d,tint,id,lit=false) {
    cast.put(lit?'LAMPS':'PANELS',[x,y,z],{stretch:[w,h,d],tint,id,glow:lit?.42:0});
  }
  function reel(x,y,spin) {
    for(const [radius,z,tint] of [[.59,.83,dark],[.53,.90,ivory],[.43,.94,steel],[.16,1,ivory]]) {
      cast.put('REELS',[x,y,z],{size:radius,tint});
    }
    for(let i=0;i<3;i++) {
      const a=spin+i*Math.PI*2/3;
      cast.put('REELS',[x+.3*Math.cos(a),y+.3*Math.sin(a),1.02],{size:.115,tint:dark});
    }
  }
  let last, pointer;
  function draw(state) {
    last=state;
    const {step,stack,queued,sent,selected,error}=state;
    cast.clear();
    box(0,-.17,0,12.2,.36,4.25,steel);
    box(0,.035,0,12,.08,4.1,dark);
    for (let j=0;j<3;j++) {
      const x=-4+j*3.35;
      box(x,1.94,0,3.24,3.8,1.58,ivory);
      box(x,3.7,.81,3.08,.19,.06,steel);
      box(x-1.13,3.7,.87,.49,.08,.05,j===1?green:gold,undefined,true);
      box(x,.44,.8,2.95,.44,.09,steel);
      for (let k=0;k<11;k++) box(x-1.25+k*.245,.44,.86,.09,.33,.08,dark);
    }
    box(-4,2.49,.79,2.94,1.88,.1,dark);
    for(const x of [-4.7,-3.3]) reel(x,2.58,step*.54);
    box(-4,1.24,.85,2.72,.27,.12,dark);
    if(stack) box(-4,1.22,1.23,1.45,.05,.93,ivory);
    box(-.65,2.48,.87,2.89,1.94,.3,steel);
    box(-.65,2.48,1.04,2.52,1.6,.12,dark);
    for(let j=0;j<7;j++) {
      const w=(j===0?1.75:.33+((j*7+step)%9)*.125);
      box(-1.67+w/2,3.03-j*.178,1.13,w,.065,.025,green,undefined,true);
    }
    for(let i=0;i<8;i++) box(-1.77+i*.32,1.18,.88,.205,.22,.18,i<stack?gold:steel,undefined,i<stack);
    for(let i=0;i<3;i++) {
      const y=2.98-i*.8;
      box(2.7,y,.86,2.76,.6,.16,dark);
      box(1.73,y,.96,.32,.32,.12,i<queued?gold:steel,undefined,i<queued);
      box(2.99,y,.98,1.63,.11,.14,i<queued?ivory:steel);
    }
    box(4.9,.44,0,1.25,.8,1.9,ivory);
    box(4.9,.91,0,1.38,.18,1.96,steel);
    for(let i=0;i<sent;i++) {
      const y=1.38+i*.83;
      box(4.84,y,0,1.7,.68,.6,i===selected?gold:ivory,i);
      box(4.84,y,.33,1.21,.15,.08,error===i?red:green,i,true);
    }
    const aspect=canvas.clientWidth/Math.max(1,canvas.clientHeight);
    engine.camera({lookAt:[0,1.78,0],distance:Math.max(10.8,20/aspect),yaw:14,pitch:13,
                   fov:40,drift:0,near:.2,far:100,now:true});
    engine.setLights([{kind:'sun',at:[-.5,.85,.65],tint:[1,.94,.8],power:3.3},
      {kind:'point',at:[4,4,5],tint:[.69,1,.88],power:35,reach:14}]);
    engine.begin(0);
    const mark=engine.pin([4.84,1.38+Math.max(0,selected)*.83,.33]);
    canvas.dataset.pin=[mark.x,mark.y].join(',');
    const hit=pointer && engine.pick(cast,...pointer,{slack:4});
    pointer=null;
    engine.end(cast.values());
    if(Number.isInteger(hit?.id)) select(hit.id);
  }
  canvas.addEventListener('click',e=>{pointer=[e.offsetX,e.offsetY];draw(last)});
  new ResizeObserver(()=>{if(last && canvas.clientWidth && !engine.gl.isContextLost())draw(last)}).observe(canvas);
  return draw;
}
