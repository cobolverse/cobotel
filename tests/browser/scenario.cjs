// SPDX-License-Identifier: MIT
// TC-PAGE-001 TC-PAGE-002 TC-PAGE-005 TC-PAGE-006 TC-PAGE-007 TC-PAGE-008 TC-PAGE-009
module.exports=async ({page,assert,gpu,width,url})=>{
  const step=page.locator('#step');
  for(let i=0;i<8;i++)await step.click();
  const buttons=page.locator('#packets button');
  assert.equal(await buttons.count(),3);
  await buttons.nth(1).click();
  assert.match(await page.locator('#detail').textContent(),/Error/);
  const raw=await page.locator('#json').textContent();
  const file=await page.locator('#download').evaluate(a=>fetch(a.href).then(r=>r.text()));
  assert.equal(file,raw);
  const [a,b,root]=JSON.parse(raw).resourceSpans[0].scopeSpans[0].spans;
  assert.equal(root.spanId,b.parentSpanId);
  assert.equal(root.spanId,a.parentSpanId);
  if(gpu){
    // TC-PAGE-010 compare the COBOL projection against ray picking.
    const canvas=page.locator("canvas");
    const [x,y]=await canvas.evaluate(c=>c.dataset.pin.split(",").map(Number));
    await buttons.nth(0).click();
    await canvas.click({position:{x,y}});
    assert.equal(await buttons.nth(1).getAttribute("aria-pressed"),"true");
    if(width>500){ await page.evaluate(()=>scrollTo(0,0));await page.screenshot({path:'build/machine.png'}); }
    await page.evaluate(()=>document.querySelector('canvas').getContext('webgl2').getExtension('WEBGL_lose_context').loseContext());
    await page.waitForFunction(()=>window.sceneReady===false);
    assert.match(await page.locator('#detail').textContent(),/Error/);
  }
  await page.locator('#reset').click();
  await page.locator('#rate').fill('0');
  for(let i=0;i<9;i++)await step.click();
  assert.equal(await buttons.count(),0);
  await page.route('**/sessions.json',r=>r.fulfill({body:'<script>throw 1</script>'}));
  await page.reload();
  await page.locator('#error').waitFor({state:'visible'});
  await page.unroute('**/sessions.json');
  await page.locator('#retry').click();
  await step.waitFor({state:'visible'});
}
