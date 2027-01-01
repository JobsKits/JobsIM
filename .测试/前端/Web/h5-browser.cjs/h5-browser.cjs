// Created by Jobs on 2026年11月18日，星期三.
const fs=require('node:fs'),path=require('node:path'),os=require('node:os'),assert=require('node:assert/strict');
const {pathToFileURL}=require('node:url');
const {randomUUID}=require('node:crypto');
const {chromium}=require(process.env.JOBSIM_PLAYWRIGHT_MODULE||'playwright');
const {installChatFixture}=require('../会话接口夹具.cjs');
const root=path.resolve(__dirname,'../../../..'),web=path.join(root,'项目代码/大前端代码/PC／Web端代码/Web');
const out=process.env.JOBSIM_H5_OUTPUT||path.join(root,'.项目相关报告/测试/前端/Web/20261118-H5适配',String(Date.now()));
fs.mkdirSync(out,{recursive:true});
const results=[],errors=[];
async function check(name,fn){try{await fn();results.push({name,status:'passed'});}catch(e){results.push({name,status:'failed',error:e.message});}}
(async()=>{
 const {createServer}=await import(pathToFileURL(path.join(web,'node_modules/vite/dist/node/index.js')).href);
 const vite=await createServer({root:web,configFile:false,cacheDir:fs.mkdtempSync(path.join(os.tmpdir(),'JobsIM-H5-Vite-')),server:{host:'127.0.0.1',port:0,watch:null,hmr:false}});
 await vite.listen();const url='http://127.0.0.1:'+vite.httpServer.address().port;
 const browser=await chromium.launch({headless:true,executablePath:process.env.BROWSER_EXECUTABLE||'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',args:['--use-fake-ui-for-media-stream','--use-fake-device-for-media-stream']});
 try{
  await require('./mobile-interactions.cjs')(browser, url, check);
  await require('./chat-feedback.cjs')(browser, url, check);
  const context=await browser.newContext({viewport:{width:390,height:844},isMobile:true,hasTouch:true,deviceScaleFactor:2});
  await context.addInitScript(()=>{const vv=new EventTarget();Object.assign(vv,{height:innerHeight,width:innerWidth,scale:1,offsetTop:0,offsetLeft:0});Object.defineProperty(window,'visualViewport',{configurable:true,value:vv});window.__h5Viewport=(height,top=0,scale=1)=>{Object.assign(vv,{height,width:innerWidth,offsetTop:top,scale});vv.dispatchEvent(new Event('resize'));};});
  const page=await context.newPage();page.setDefaultTimeout(5000);page.on('pageerror',e=>errors.push(e.message));const fixture=await installChatFixture(page, {featureOverrides: {groups: true}});
  await page.goto(url,{waitUntil:'domcontentloaded',timeout:30000});await page.locator('.conversation-row').first().waitFor({timeout:15000});await page.evaluate(()=>window.__h5Viewport(innerHeight));await page.waitForTimeout(50);
  await check('mobile conversation touch navigation',async()=>{await page.locator('.conversation-row').first().tap();await page.locator('.composer textarea').waitFor({state:'visible'});});
  await check('touch send remains usable',async()=>{await page.locator('.composer textarea').fill('H5 isolated message');await page.locator('.send-button').tap();await page.locator('.thread-body').getByText('H5 isolated message',{exact:true}).waitFor();});
  await check('keyboard visible viewport keeps composer inside',async()=>{await page.locator('.composer textarea').focus();await page.evaluate(()=>window.__h5Viewport(300));await page.waitForFunction(()=>document.documentElement.style.getPropertyValue('--visible-height')==='300px');const box=await page.locator('.composer').boundingBox();assert(box&&box.y>=0&&box.y+box.height<=301,JSON.stringify(box));const history=await page.locator('.thread-body').boundingBox();assert(history&&history.height>=32,'keyboard must retain readable message area');});
  await page.evaluate(()=>window.__h5Viewport(innerHeight));await page.waitForTimeout(30);
  await check('keyboard viewport offset keeps app visible',async()=>{await page.locator('.composer textarea').focus();await page.evaluate(()=>window.__h5Viewport(340,80));await page.waitForFunction(()=>document.documentElement.style.getPropertyValue('--visible-top')==='80px');const box=await page.locator('.app').boundingBox();assert(box&&box.y>=79&&box.y+box.height<=421,JSON.stringify(box));});
  await page.evaluate(()=>window.__h5Viewport(innerHeight));await page.waitForTimeout(30);
  await check('pinch zoom retains document layout',async()=>{const before=await page.locator('.app').boundingBox();await page.evaluate(()=>window.__h5Viewport(420,0,2));await page.waitForTimeout(50);const after=await page.locator('.app').boundingBox();assert.equal(after.height,before.height);assert(!await page.locator('meta[name=viewport]').getAttribute('content').then(x=>/user-scalable=no|maximum-scale=1/.test(x)));});
  await check('pinched visual viewport excludes an offscreen message still inside the layout container',async()=>{
   const result=await page.evaluate(async()=>{const {isRectInVisibleViewport}=await import('/Src/useVisibleViewport.ts');window.__h5Viewport(230,0,2);const container=new DOMRect(0,0,390,844),message=new DOMRect(20,300,100,44);return {legacy:message.bottom<=Math.min(innerHeight,container.bottom),current:isRectInVisibleViewport(message,container)};});assert(result.legacy&&!result.current);
  });
  await check('visible read bounds also exclude shifted viewport top and horizontal clipping',async()=>{
   assert(await page.evaluate(async()=>{const {isRectInVisibleViewport}=await import('/Src/useVisibleViewport.ts');window.__h5Viewport(230,80,2);visualViewport.offsetLeft=30;visualViewport.width=300;const box=new DOMRect(0,0,390,844);const result=!isRectInVisibleViewport(new DOMRect(50,40,100,30),box)&&!isRectInVisibleViewport(new DOMRect(5,100,100,30),box)&&isRectInVisibleViewport(new DOMRect(50,100,100,30),box);visualViewport.offsetLeft=0;visualViewport.width=innerWidth;return result;}));
  });
  await check('coupled layout and visual viewport shrink at 230px preserves reading and sending',async()=>{
   await page.setViewportSize({width:390,height:230});
   await page.evaluate(()=>{document.querySelector('.composer textarea').focus({preventScroll:true});window.__h5Viewport(innerHeight);});
   await page.waitForFunction(()=>innerHeight===230&&document.documentElement.dataset.keyboard==='open');
   await page.locator('.composer textarea').fill('待发送');
   const history=await page.locator('.thread-body').boundingBox(),send=await page.locator('.send-button').boundingBox();assert(history&&history.height>=32,'230px reading area');assert(send&&send.y>=0&&send.y+send.height<=231,'230px send control: '+JSON.stringify(send));
   assert(await page.locator('.composer-bottom > span').isVisible(),'connection indicator');await page.screenshot({path:path.join(out,'keyboard-390x230.png')});
  });
  await check('230px scrolling exposes a complete unobscured message text line',async()=>{
   const result=await page.evaluate(async()=>{
    const box=document.querySelector('.thread-body');
    const target=()=>[...box.querySelectorAll('.bubble p')].find(p=>p.textContent==='H5 isolated message');
    const lineOf=text=>{const range=document.createRange();range.selectNodeContents(text);return range.getClientRects()[0];};
    const source=target();let line=lineOf(source),bounds=box.getBoundingClientRect();
    box.scrollTop+=line.top+line.height/2-(bounds.top+bounds.height/2);await new Promise(resolve=>requestAnimationFrame(resolve));
    const text=target();line=lineOf(text);bounds=box.getBoundingClientRect();const hit=document.elementFromPoint(line.left+line.width/2,line.top+line.height/2);
    return {line:{top:line.top,bottom:line.bottom},bounds:{top:bounds.top,bottom:bounds.bottom},unobscured:hit===text||text.contains(hit),hit:hit?.className};
   });assert(result.line.top>=result.bounds.top&&result.line.bottom<=result.bounds.bottom&&result.unobscured,JSON.stringify(result));
   await page.screenshot({path:path.join(out,'keyboard-390x230-message-line.png')});
  });
  await page.setViewportSize({width:390,height:844});await page.evaluate(()=>window.__h5Viewport(innerHeight));
  await page.locator('.composer textarea').fill('');
  await check('touch attachment opens the browser file chooser',async()=>{await page.locator('.composer-add-button').tap();const [chooser]=await Promise.all([page.waitForEvent('filechooser'),page.locator('.composer-tools .icon-button').first().tap()]);await chooser.setFiles([]);});
  await check('touch recording with synthetic microphone retains preview and cancellation',async()=>{
   await page.locator('.audio-recorder > button').first().tap();await page.locator('.audio-recorder button').filter({hasText:'停止并试听'}).waitFor();await page.waitForTimeout(1200);
   await page.locator('.audio-recorder button').filter({hasText:'停止并试听'}).tap();await page.locator('.audio-recording-preview audio').waitFor();
   await page.setViewportSize({width:390,height:300});await page.evaluate(()=>window.__h5Viewport(innerHeight));await page.waitForTimeout(60);assert((await page.locator('.thread-body').boundingBox()).height>=32);
   await page.locator('.audio-recording-preview button').filter({hasText:'取消录音'}).scrollIntoViewIfNeeded();await page.locator('.audio-recording-preview button').filter({hasText:'取消录音'}).tap();await page.locator('.audio-recording-preview').waitFor({state:'hidden'});
  });
  await check('holding the mobile microphone and releasing sends one original voice message',async()=>{
   await page.setViewportSize({width:390,height:844});await page.evaluate(()=>window.__h5Viewport(innerHeight));
   const cdp=await context.newCDPSession(page);
   try {
    const control=page.locator('.audio-hold-button');
    await control.scrollIntoViewIfNeeded();
    const bounds=await control.boundingBox(), x=bounds.x+bounds.width/2, y=bounds.y+bounds.height/2;
    const before=fixture.messages.filter(row=>row.type==='audio').length;
    await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x,y}]});
    await page.locator('.audio-recorder button').filter({hasText:'停止并试听'}).waitFor();
    await page.waitForTimeout(1200);
    await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
    await page.locator('.thread-body .message audio').waitFor();
    await page.locator('.audio-total-duration').filter({hasText:/0:0[1-9]/}).waitFor();
    assert(await page.locator('.thread-body .message audio').evaluate(element=>element.paused && element.currentTime===0));
    assert.equal(fixture.messages.filter(row=>row.type==='audio').length,before+1);
    await page.locator('.audio-recording-preview').waitFor({state:'hidden'});
   } finally {await cdp.detach();}
  });
  await page.evaluate(()=>window.__h5Viewport(innerHeight));
  for(const [width,height]of [[320,568],[390,844],[430,932],[844,390]]){
   await page.setViewportSize({width,height});await page.evaluate(()=>window.__h5Viewport(innerHeight));
   await page.waitForFunction(()=>getComputedStyle(document.documentElement).getPropertyValue('--visible-height').trim()===innerHeight+'px');
   await check(`layout ${width}x${height}`,async()=>{assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));assert(!await page.locator('.sidebar').isVisible(),'phone conversation must retain single-pane navigation');const b=await page.locator('.composer-add-button, .send-button').boundingBox();assert(b&&b.x>=0&&b.x+b.width<=width+1&&b.y+b.height<=height+1,JSON.stringify(b));const history=await page.locator('.thread-body').boundingBox();assert(history&&history.height>=48,'conversation history must remain visible');});
   await page.screenshot({path:path.join(out,`chat-${width}x${height}.png`)});
  }
  await check('CtrlK follows the visible sidebar on coarse-pointer landscape',async()=>{await page.keyboard.press('Control+k');await page.locator('.modal input').press('Escape');await page.locator('.modal').waitFor({state:'hidden'});});
  await check('touch return to conversation list',async()=>{await page.locator('.thread-header button[aria-label="返回"]').tap();await page.locator('.conversation-row').first().waitFor({state:'visible'});});
  await check('mobile authentication modal fits visible viewport',async()=>{
   fixture.setSignedIn(false);await page.reload();await page.getByRole('button',{name:'登录',exact:true}).click();
   await page.locator('.modal input').first().focus();await page.evaluate(()=>window.__h5Viewport(320));await page.waitForFunction(()=>document.documentElement.style.getPropertyValue('--visible-height')==='320px');
   const b=await page.locator('.modal').boundingBox();assert(b&&b.y>=0&&b.y+b.height<=321,JSON.stringify(b));
  });
  fixture.setSignedIn(true);await page.reload();
  await page.evaluate(()=>window.__h5Viewport(innerHeight));await page.keyboard.press('Escape');
  if(await page.locator('.modal').count())await page.locator('.modal .modal-close, .modal-overlay > .modal button[aria-label]').first().click();
  await page.locator('.rail-bottom button[aria-label="设置"]').tap();await page.locator('.settings-content').waitFor();
  const settings = page.locator('.settings-content');
  const group = (name) => settings.getByRole('button', { name, exact: true });
  const basic = group('基础设置');
  const theme = settings.getByRole('button', { name: /^主题切换/ });
  const chooseLanguage = async (label, locale) => {
   await settings.locator('a[href*="settings=language"]').tap();
   await settings.getByRole('button', { name: label, exact: true }).tap();
   await page.waitForFunction(locale => document.documentElement.lang === locale, locale);
  };
  const chooseFont = async (label, font) => {
   await settings.getByRole('button', { name: /^字号/ }).tap();
   const dialog = page.getByRole('dialog', { name: '字号', exact: true });
   const bounds = await dialog.boundingBox();
   assert(bounds && bounds.y >= 0 && Math.abs(bounds.y + bounds.height - await page.evaluate(() => visualViewport.height)) <= 1);
   await dialog.getByRole('button', { name: label }).tap();
   await page.waitForFunction(font => document.documentElement.dataset.font === font, font);
   await dialog.getByRole('button', { name: '完成', exact: true }).tap();
   await dialog.waitFor({ state: 'hidden' });
  };
  await check('mobile settings open through the gear and follow iOS group order', async () => {
   assert.equal(await page.getByRole('navigation', { name: '设置', exact: true }).count(), 0);
   const groups = ['基础设置', '隐私', '账号管理', '存储与数据', '连接与帮助'];
   let previousTop = -1;
   for (const name of groups) {
    const bounds = await group(name).boundingBox();
    assert(bounds && bounds.y > previousTop, name);
    previousTop = bounds.y;
   }
   assert.equal(await basic.getAttribute('aria-expanded'), 'true');
   await basic.tap();
   assert.equal(await basic.getAttribute('aria-expanded'), 'false');
   assert.equal(await theme.count(), 0);
   await basic.tap();
   await theme.waitFor();
   await page.screenshot({ path: path.join(out, 'settings-390-overview.png') });
  });
  await check('mobile settings children support in-page and browser back navigation', async () => {
   const showLink = async (name, label) => {
    const header = group(name);
    if (await header.getAttribute('aria-expanded') === 'false') await header.tap();
    return settings.getByRole('link', { name: label, exact: true });
   };
   await (await showLink('账号管理', '账号与安全')).tap();
   await page.getByRole('heading', { name: '账号与安全', exact: true }).waitFor();
   assert.equal(await basic.count(), 0);
   await page.getByRole('button', { name: '返回', exact: true }).tap();
   await basic.waitFor();
   const dataTools = await showLink('存储与数据', '数据工具');
   await dataTools.scrollIntoViewIfNeeded();
   const scrollTop = await settings.evaluate(element => element.scrollTop);
   await dataTools.tap();
   await page.getByRole('heading', { name: '数据工具', exact: true }).waitFor();
   await page.goBack();
   await basic.waitFor();
   await page.waitForFunction(top => Math.abs(document.querySelector('.settings-content').scrollTop - top) < 2, scrollTop);
  });
  await check('notification preview is opt-in, survives reload and can be revoked from another tab', async () => {
   const previewOff = settings.getByRole('button', { name: /^通知预览\s+已关闭$/ });
   const previewOn = settings.getByRole('button', { name: /^通知预览\s+已开启$/ });
   await previewOff.tap();
   await previewOn.waitFor();
   await page.reload();
   await previewOn.waitFor();
   const second = await context.newPage();
   try {
    await second.goto(new URL('/Logo.svg', url).href);
    await second.evaluate(() => {
     const key = Object.keys(localStorage).find(name => name.startsWith('jobsim.notificationPreview:'));
     if (!key) throw Error('Missing account preview preference');
     localStorage.removeItem(key);
    });
   } finally { await second.close(); }
   await previewOff.waitFor();
  });
  await check('privacy preferences use the server and reconcile an interrupted save on reread', async () => {
   let discoveryAllowed = true;
   let confirmationRequired = false;
   const discoveryWrites = [], confirmationWrites = [];
   await page.route('**/api/me/profile-discovery', route => {
    if (route.request().method() === 'PUT') {
     const { allowed } = route.request().postDataJSON();
     discoveryWrites.push(allowed);
     discoveryAllowed = allowed;
     return route.abort('failed');
    }
    return route.fulfill({json: {allowed: discoveryAllowed}});
   });
   await page.route('**/api/conversations/invitation-confirmation', route => {
    if (route.request().method() === 'PUT') {
     const { enabled } = route.request().postDataJSON();
     confirmationWrites.push(enabled);
     confirmationRequired = enabled;
    }
    return route.fulfill({json: {enabled: confirmationRequired}});
   });
   await page.reload();
   await basic.waitFor();
   const discovery = settings.getByRole('switch', { name: '允许通过用户名发现我', exact: true });
   const confirmation = settings.getByRole('switch', { name: '入群确认', exact: true });
   await discovery.waitFor();
   await confirmation.waitFor();
   assert.equal(await discovery.getAttribute('aria-checked'), 'true');
   assert.equal(await confirmation.getAttribute('aria-checked'), 'false');
   await discovery.tap();
   await settings.getByRole('button', { name: /^允许通过用户名发现我.*重新加载/ }).tap();
   await discovery.and(settings.locator('[aria-checked="false"]')).waitFor();
   assert.deepEqual(discoveryWrites, [false]);
   await confirmation.tap();
   await confirmation.and(settings.locator('[aria-checked="true"][aria-busy="false"]')).waitFor();
   assert.deepEqual(confirmationWrites, [true]);
   await page.reload();
   await discovery.and(settings.locator('[aria-checked="false"]')).waitFor();
   await confirmation.and(settings.locator('[aria-checked="true"]')).waitFor();
  });
  await check('pending invitation acceptance reconciles against the same invitation', async () => {
   const invite = {
    id: randomUUID(), conversationId: randomUUID(), title: '等待确认的测试群',
    inviterName: '林间', expiresAt: new Date(Date.now() + 60_000).toISOString(),
   };
   const acceptRequests = [];
   await page.route('**/api/conversations/member-invitations', route =>
    route.fulfill({json: {items: [invite]}}));
   await page.route('**/api/conversations/member-invitations/accept', route => {
    acceptRequests.push(route.request().postDataJSON());
    return acceptRequests.length === 1 ? route.abort('failed') :
     route.fulfill({json: {status: 'joined', conversation: {id: invite.conversationId}}});
   });
   await group('待确认的群邀请').tap();
   await settings.getByText(invite.title, { exact: true }).waitFor();
   await group('接受').tap();
   await settings.getByText('暂无待确认的群邀请', { exact: true }).waitFor();
   assert.deepEqual(acceptRequests, [{inviteId: invite.id}, {inviteId: invite.id}]);
  });
  await page.setViewportSize({width:320,height:568});await page.evaluate(()=>window.__h5Viewport(innerHeight));
  const locales = await page.evaluate(async () => (await import('/Src/i18n.ts')).languages);
  for (const [font, label] of [['small', /^(小|小号)$/], ['normal', /^标准$/], ['large', /^(大|大号)$/]]) {
   await chooseFont(label, font);
   for (const [locale, language] of Object.entries(locales)) {
    await check('mobile ' + font + ' font ' + locale, async () => {
     await chooseLanguage(language, locale);
     assert(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth));
    });
   }
   await chooseLanguage(locales['zh-CN'], 'zh-CN');
  }
  for (const [themeChoice, palette, name] of [
   ['light', 'light', '浅色'], ['dark', 'dark', '深色'], ['system', 'light', '跟随系统']
  ]) {
   await check('mobile theme ' + themeChoice, async () => {
    await theme.tap();
    await page.waitForFunction(([choice, palette]) => JSON.parse(localStorage.getItem('jobsim.theme')) === choice &&
      document.documentElement.dataset.theme === palette, [themeChoice, palette]);
    await settings.getByRole('button', { name: new RegExp('^主题切换.*' + name) }).waitFor();
    assert.equal(await page.getByRole('dialog').count(), 0);
    if (themeChoice === 'dark') await page.screenshot({ path: path.join(out, 'settings-320-dark-large.png') });
   });
  }
  await page.screenshot({path:path.join(out,'settings-320-large.png')});
  await check('landscape touch settings retain the mobile navigation', async () => {
   await page.setViewportSize({ width: 844, height: 390 });
   await page.evaluate(() => window.__h5Viewport(innerHeight));
   await basic.waitFor();
   assert.equal(await page.getByRole('navigation', { name: '设置', exact: true }).count(), 0);
  });
  await page.locator('.settings-header button[aria-label="返回"]').tap();
  await check('account addition returns from the login card and keeps that route after a failed login',async()=>{
   await page.setViewportSize({width:390,height:844});
   await page.evaluate(()=>window.__h5Viewport(innerHeight));
   await page.route('**/api/auth/login',route=>route.fulfill({
    status:401,json:{error:{code:'INVALID_CREDENTIALS',message:'Private authentication diagnostic'}},
   }));
   const openAddition=async()=>{
    await page.getByRole('button',{name:'切换账号',exact:true}).tap();
    await page.getByRole('button',{name:'登录其他账号',exact:true}).tap();
   };
   const profile=page.getByRole('dialog',{name:'Jobs',exact:true});
   const login=page.getByRole('dialog',{name:'登录',exact:true});
   await page.locator('button.me-avatar').tap();
   await profile.waitFor();
   await page.evaluate(()=>window.__h5Viewport(220));
   await page.waitForFunction(()=>document.querySelector('.personal-center-modal').clientHeight<=188);
   assert(await profile.evaluate(dialog=>{
    dialog.scrollTop=dialog.scrollHeight;
    return dialog.scrollTop>0&&getComputedStyle(dialog).scrollbarWidth==='none';
   }));
   await page.evaluate(()=>window.__h5Viewport(innerHeight));
   await openAddition();
   assert.equal(await login.locator('input[name=username]').inputValue(),'');
   await login.locator('input[name=username]').fill('different_user');
   await login.locator('input[name=password]').fill('invalid fixture password');
   await login.getByRole('button',{name:'登录',exact:true}).tap();
   await page.getByRole('status').getByText('用户名、密码或验证信息不正确。',{exact:true}).waitFor();
   assert.equal(await page.getByText('Private authentication diagnostic',{exact:true}).count(),0);
   const returnToApp=login.getByRole('button',{name:'返回应用',exact:true});
   await returnToApp.locator('svg[aria-hidden="true"]').waitFor();
   assert.equal(await login.locator('button.primary + button').and(returnToApp).count(),1);
   await returnToApp.tap();
   await profile.waitFor();
   assert.equal(await page.getByText('用户名、密码或验证信息不正确。',{exact:true}).count(),0);
   await page.route("**/api/website-contact",route=>route.fulfill({json:{}}));
   await page.route("**/api/website-contact/history",route=>route.fulfill({json:{items:[]}}));
   for(const name of ['注册','找回密码']){
    await openAddition();
    const address=page.url();
    await login.getByRole('button',{name,exact:true}).tap();
    const dialog=page.getByRole('dialog',{name:name==='找回密码'?'联系 JobsIM 客服':name,exact:true});
    await dialog.waitFor();
    if(name==='找回密码'){
      await dialog.getByRole("log").waitFor();
      assert.equal(context.pages().length,1);
      assert.equal(page.url(),address);
    }
    assert.equal(await dialog.getByRole('button',{name:'返回应用',exact:true}).count(),0);
    await dialog.getByRole('button',{name:'登录',exact:true}).tap();
    await returnToApp.tap();
    await profile.waitFor();
   }
   await openAddition();
   await login.getByRole('button',{name:'找回密码',exact:true}).tap();
   await page.getByRole('dialog',{name:'联系 JobsIM 客服',exact:true}).getByRole('button',{name:'关闭',exact:true}).tap();
   await returnToApp.tap();
   await profile.waitFor();
   await profile.getByRole('button',{name:'关闭',exact:true}).tap();
  });
  await check('current account swipe and personal logout share confirmation',async()=>{
   let logoutRequests=0;
   page.on('request',request=>{
    if(new URL(request.url()).pathname==='/api/auth/logout'&&request.method()==='POST')logoutRequests++;
   });
   const profile=page.getByRole('dialog',{name:'Jobs',exact:true});
   const confirm=page.getByRole('dialog',{name:'退出登录',exact:true});
   const choose=page.getByRole('dialog',{name:'切换账号',exact:true});
   await page.locator('button.me-avatar').tap();
   await profile.getByRole('button',{name:'退出登录',exact:true}).tap();
   await confirm.getByRole('button',{name:'取消',exact:true}).tap();
   await profile.getByRole('button',{name:'切换账号',exact:true}).tap();
   const row=await choose.locator('.account-switch-row').boundingBox();
   assert(row,'current account row');
   const input=await context.newCDPSession(page);
   const y=row.y+20;
   async function swipe(){
    await input.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x:row.x+170,y}]});
    await input.send('Input.dispatchTouchEvent',{type:'touchMove',touchPoints:[{x:row.x+95,y}]});
    await input.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
   }
   await swipe();
   await confirm.getByRole('button',{name:'取消',exact:true}).tap();
   await choose.waitFor();
   assert.equal(logoutRequests,0);
   await swipe();
   await confirm.getByRole('button',{name:'退出登录',exact:true}).tap();
   const login=page.getByRole('dialog',{name:'登录',exact:true});
   await login.waitFor();
   assert.equal(logoutRequests,1);
   assert.equal(await login.getByRole('button',{name:'返回应用',exact:true}).count(),0);
   await input.detach();
  });
  await check('no unhandled page errors',()=>assert.deepEqual(errors,[]));await context.close();
 }finally{await browser.close();await vite.close();}
 const failed=results.filter(r=>r.status==='failed');fs.writeFileSync(path.join(out,'summary.json'),JSON.stringify({status:failed.length?'failed':'passed',results,errors,scope:'Chrome mobile/touch, synthetic microphone and explicit visualViewport fixture; not physical iOS/Android keyboard, real microphone or real HTTPS'},null,2));console.log(JSON.stringify({out,passed:results.length-failed.length,failed}));if(failed.length)process.exitCode=1;
})().catch(e=>{fs.writeFileSync(path.join(out,'harness-error.txt'),e.stack);console.error(e);process.exitCode=1});
