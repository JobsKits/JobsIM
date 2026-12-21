// Created by Jobs on 2026年12月12日，星期六.
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { installChatFixture } = require('../会话接口夹具.cjs');

module.exports = async function mobileInteractions(browser, url, check) {
  const context = await browser.newContext({ viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true, locale: 'zh-CN' });
  const page = await context.newPage();
  page.setDefaultTimeout(6500);
  const fixture = await installChatFixture(page, { featureOverrides: { avatars: true } });
  const peer = fixture.messages[0].senderId, actor = fixture.messages[1].senderId;
  let requests = ['first', 'last'].map(name => ({ id: randomUUID(), requesterId: name, recipientId: actor, state: 'pending' }));
  const peerContact = { id: peer, username: 'lin_fixture', displayName: '林间' };
  await page.route('**/api/contacts', route => route.fulfill({ json: { items: [peerContact], requests } }));
  await page.route('**/api/contacts/requests/*/*', async route => {
    const id = new URL(route.request().url()).pathname.split('/').at(-2);
    requests = requests.filter(row => row.id !== id);
    await route.fulfill({ json: {} });
  });
  const operations = [], posts = [];
  let cancelReachable = true, originalSession, activeSession;
  const bootstrap = { deploymentId: randomUUID(), restoreEpoch: '1', features: { auth_refresh: true, send_admission: true, media: true, avatars: true } };
  await page.route('**/api/bootstrap', route => route.fulfill({ json: bootstrap }));
  const originalContext = page.waitForResponse(r => new URL(r.url()).pathname === "/api/auth/context").then(r => r.json());
  await page.exposeFunction("__recordUpload", id => posts.push(id));
  await page.route('**/api/me', route => route.fulfill({json:{id:actor, username:'chat_fixture', displayName:'Jobs'}}));
  await page.route('**/api/me/avatar/operations/*', route => {
    const id = new URL(route.request().url()).pathname.split('/').at(-1);
    operations.push({method:route.request().method(), id});
    if (!cancelReachable && route.request().method() === 'DELETE') return route.abort('timedout');
    return route.fulfill({json:{ operationId:id, status:cancelReachable ? 'cancelled' : 'prepared', current:false }});
  });
  await page.addInitScript(() => {
    const fetch = window.fetch.bind(window);
    window.__uploadIds = [];
    window.fetch = (url, options) => {
      if (new URL(url, location.href).pathname === '/api/me/avatar' && options.method === 'POST') {
        window.__uploadIds.push(options.body.get('requestId'));
        void window.__recordUpload(options.body.get('requestId'));
        return new Promise((_, reject) => options.signal.addEventListener('abort', () => {
          window.__uploadWasAborted = true;
          reject(options.signal.reason);
        }, { once: true }));
      }
      return fetch(url, options);
    };
  });
  const contacts = page.locator('.rail-links button[aria-label="联系人"]');
  const messageTab = page.locator('.message-tab-wrap > button');
  try {
    await page.goto(url);
    originalSession = await originalContext;
    await check('incoming requests update contact tab and last resolution returns to contacts', async () => {
      await contacts.locator('.tab-count', {hasText:'2'}).waitFor();
      await contacts.tap();
      await page.getByRole('button', { name: /新的朋友/ }).tap();
      await page.locator('.contact-request').first().locator('button').first().tap();
      await page.waitForFunction(() => document.querySelectorAll('.contact-request').length === 1);
      await page.locator('.contact-request').locator('button').last().tap();
      await page.getByRole('dialog').waitFor({state:'hidden'});
      await page.getByRole('button', {name:'新的朋友'}).waitFor();
      assert.equal(await contacts.locator('.tab-count').count(), 0);
    });
    await check('starred contacts stay above the current user and persist only for this account', async () => {
      const heading = page.locator('.contact-stars-heading');
      const row = page.locator(`[data-contact-id="${peer}"]`);
      await heading.filter({ hasText: '星标朋友 (0)' }).waitFor();
      await row.scrollIntoViewIfNeeded();
      const bounds = await row.boundingBox();
      await page.mouse.move(bounds.x + bounds.width / 2, bounds.y + bounds.height / 2);
      await page.mouse.down();
      await page.getByRole('menuitem', { name: '设为星标朋友' }).waitFor();
      await page.mouse.up();
      await page.getByRole('menuitem', { name: '设为星标朋友' }).tap();
      await heading.filter({ hasText: '星标朋友 (1)' }).waitFor();
      const [y, ownY] = await Promise.all([row.boundingBox(), page.locator('.contact-current-account').boundingBox()]);
      assert(y && ownY && y.y < ownY.y);
      assert.equal(await row.count(), 1);
      await heading.tap();
      await row.waitFor({ state: 'hidden' });
      await heading.tap();
      await row.waitFor();
      await page.reload();
      await contacts.tap();
      await heading.filter({ hasText: '星标朋友 (1)' }).waitFor();
      activeSession = { ...originalSession, familyId: randomUUID(), deviceId: randomUUID(), user: {
        ...originalSession.user, id: randomUUID(), username: 'separate_stars',
      } };
      const authRoute = route => route.fulfill({ json: activeSession });
      await page.route('**/api/auth/context', authRoute);
      try {
        await page.evaluate(async () => (await import('/Src/AuthSession.ts')).clearPublicAuth());
        await page.reload();
        await contacts.tap();
        await heading.filter({ hasText: '星标朋友 (0)' }).waitFor();
        await row.waitFor();
      } finally {
        await page.unroute('**/api/auth/context', authRoute);
        await page.evaluate(async () => (await import('/Src/AuthSession.ts')).clearPublicAuth());
        await page.reload();
        await contacts.tap();
      }
      await heading.filter({ hasText: '星标朋友 (1)' }).waitFor();
      await row.press('Shift+F10');
      await page.getByRole('menuitem', { name: '取消星标' }).tap();
      await heading.filter({ hasText: '星标朋友 (0)' }).waitFor();
    });
    await check('long press clears only outer unread, persists and counts later arrivals', async () => {
      await messageTab.tap();
      const row = page.locator('.conversation-row .unread').first();
      await messageTab.locator('.tab-count', {hasText:'1'}).waitFor();
      const bounds = await messageTab.boundingBox();
      await page.mouse.move(bounds.x + bounds.width / 2, bounds.y + bounds.height / 2);
      await page.mouse.down();
      await page.getByRole('menuitem', {name:'全部已读'}).waitFor();
      await page.mouse.up();
      await page.getByRole('menuitem', {name:'全部已读'}).tap();
      await messageTab.locator('.tab-count').waitFor({state:'hidden'});
      assert.equal(await row.textContent(), '1');
      await page.reload();
      await row.waitFor();
      assert.equal(await messageTab.locator('.tab-count').count(), 0);
      const conversation = fixture.seed().conversations[0];
      const next = {...fixture.messages[0], id:randomUUID(), clientMsgId:randomUUID(), sequence:'3', senderId:peer,
        text:'下一条未读', createdAt:new Date().toISOString(), updatedAt:new Date().toISOString()};
      fixture.messages.push(next);
      conversation.cursor = next.sequence;
      await page.evaluate(() => window.dispatchEvent(new Event('online')));
      await messageTab.locator('.tab-count', {hasText:'1'}).waitFor();
      assert.equal(await row.textContent(), '2');
    });
    await check('text admission is recovered once on tap and denied drafts are retained', async () => {
      const conversation = fixture.seed().conversations[0];
      const {sendAdmission, ...summary} = conversation;
      const list = '**/api/conversations', detail = list+'/'+conversation.id;
      await page.route(list, route => route.fulfill({json:{items:[summary]}}));
      let lookups = 0, writable = true;
      await page.route(detail, route => {
        lookups++;
        return route.fulfill({json:writable ? conversation : {...summary, readOnly:true}});
      });
      try {
        await page.reload();
        await page.locator('.conversation-row').first().tap();
        assert.equal(await page.locator('#conversation .notice-banner').count(), 0);
        const input = page.locator('.composer textarea');
        const publish = page.locator('.send-button');
        await input.fill('🥳');
        assert(await publish.isEnabled());
        assert.equal(lookups, 0);
        const sent = page.waitForResponse(r => r.url().endsWith('/'+conversation.id+'/messages') &&
          r.request().method() === 'POST' && r.request().postDataJSON().text === '🥳');
        await publish.evaluate(button => { button.click(); button.click(); });
        await sent;
        assert.equal(lookups, 1);
        assert.equal(fixture.messages.filter(row => row.text === '🥳').length, 1);
        writable = false;
        await input.fill('保留🙂');
        const denied = page.waitForResponse(r => r.url().endsWith('/'+conversation.id) && r.request().method() === 'GET');
        await publish.tap();
        await denied;
        assert.equal(await input.inputValue(), '保留🙂');
        assert.equal(fixture.messages.filter(row => row.text === '保留🙂').length, 0);
        writable = true;
        await page.route(detail + '/messages', route => route.request().method() === 'POST'
          ? route.fulfill({status:409, json:{error:{code:'SEND_ADMISSION_CHANGED'}}})
          : route.fallback());
        try {
          await input.fill('权限已变🥁');
          const rejected = page.waitForResponse(r => r.url().endsWith('/'+conversation.id+'/messages') && r.status() === 409);
          await publish.tap();
          await rejected;
          await page.waitForFunction(() => document.querySelector('.composer textarea').value === '权限已变🥁');
        } finally { await page.unroute(detail + '/messages'); }
        await input.fill('');
      } finally {
        await page.unroute(detail);
        await page.unroute(list);
        await page.reload();
        await page.locator('.conversation-row').first().waitFor();
      }
    });
    await check('mobile composer prebuilds tools and lets the time line follow without hiding emoji', async () => {
      await page.locator('.conversation-row').first().tap();
      const panel = page.locator('.composer-panel');
      const timeline = page.locator('.thread-body');
      const add = page.locator('.composer-add-button');
      const input = page.locator('.composer textarea');
      const emoji = page.locator('.composer-emoji');
      const closed = await timeline.boundingBox();
      assert(await panel.locator('.composer-tools button').count() > 0);
      assert.equal(await panel.getAttribute('inert'), '');
      await add.tap();
      await page.waitForFunction(() => document.querySelector('.composer-panel').getBoundingClientRect().height >= 44);
      assert((await timeline.boundingBox()).height < closed.height);
      await add.tap();
      await page.waitForFunction(() => document.querySelector('.composer-panel').getBoundingClientRect().height < 1);
      assert(Math.abs((await timeline.boundingBox()).height - closed.height) < 2);
      await input.fill('第一行');
      await input.press('Enter');
      assert.equal(await input.inputValue(), '第一行\n');
      assert.equal(await add.count(), 0);
      assert(await emoji.isVisible());
      assert(await page.locator('.send-button').isEnabled());
      await input.fill('');
      await page.locator('.thread-header button[aria-label="返回"]').tap();
    });
    await check('emoji panel and mixed Unicode draft both send through composer', async () => {
      await page.locator('.conversation-row').first().tap();
      const input = page.locator('.composer textarea');
      for (const prefix of ['', '你好']) {
        await input.fill(prefix);
        await page.locator('.composer button[aria-label="表情"]').tap();
        await page.locator('.emoji-grid button').first().tap();
        assert.equal(await input.inputValue(), prefix+'😊');
        await page.locator('.send-button').tap();
        await page.locator('.bubble').getByText(prefix+'😊', {exact:true}).waitFor();
      }
      fixture.seed().conversations[0].readOnly = true;
      await page.evaluate(() => window.dispatchEvent(new Event('online')));
      await page.waitForFunction(() => document.querySelector('.composer button[aria-label="添加附件"]')?.disabled);
      assert.equal(await page.getByText(/当前会话只读/).count(), 0);
      await page.locator('.thread-header button[aria-label="返回"]').tap();
    });
    await check('mobile avatar history caps a second pull and collapses upward', async () => {
      const history = '**/api/me/avatar/history';
      const bytes = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aENsAAAAASUVORK5CYII=', 'base64');
      await page.route(history, route => route.fulfill({ json: { items: ['first', 'second'].map(id => ({
        id, avatarURL: '/api/avatars/' + id, contentType: 'image/png',
      })) } }));
      await page.route('**/api/avatars/*', route => route.fulfill({ contentType: 'image/png', body: bytes }));
      const cdp = await context.newCDPSession(page);
      const pull = async (x, y, delta) => {
        await cdp.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x, y }] });
        await cdp.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [{ x, y: y + delta }] });
        await cdp.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
      };
      try {
        await page.locator('.rail-bottom .me-avatar').tap();
        const header = await page.locator('.profile-header').boundingBox();
        await pull(header.x + 25, header.y + 21, 48);
        const region = page.getByRole('region', { name: '头像历史' });
        await region.locator('img').waitFor();
        const before = await region.boundingBox();
        await pull(before.x + 32, before.y + 52, 58);
        const capped = await region.boundingBox();
        assert.equal(capped.height, before.height);
        assert.equal(capped.y, before.y);
        await pull(capped.x + 32, capped.y + 94, -48);
        await region.waitFor({ state: 'hidden' });
      } finally {
        await cdp.detach();
        await page.keyboard.press('Escape');
        await page.unroute(history);
        await page.unroute('**/api/avatars/*');
      }
    });
    await check('avatar confirmation continues or aborts the original transfer', async () => {
      await page.locator('.rail-bottom .me-avatar').tap();
      await page.locator('.profile-avatar-actions input').setInputFiles({name:'preview.png', mimeType:'image/png', buffer:Buffer.from([137,80,78,71])});
      await page.waitForFunction(() => window.__uploadIds.length === 1);
      await page.locator('.avatar-upload-indicator').tap();
      const buttons = page.locator('.auth-entry-actions button');
      assert.deepEqual(await buttons.allTextContents(), ['继续上传','取消上传']);
      await buttons.first().tap();
      assert.equal(await page.evaluate(() => !!window.__uploadWasAborted), false);
      await page.locator('.avatar-upload-indicator').tap();
      const cancellation = page.waitForResponse(r => r.url().includes('/me/avatar/operations/') && r.request().method() === 'DELETE');
      await buttons.last().tap();
      await cancellation;
      await page.waitForFunction(() => window.__uploadWasAborted === true);
      await page.locator('.avatar-upload-indicator').waitFor({state:'hidden'});
      const [id] = await page.evaluate(() => window.__uploadIds);
      assert.deepEqual(operations, [{method:'DELETE', id}]);
      await page.getByRole('button', {name:'更换头像'}).waitFor();
    });
    await check('interrupted avatar cancellation retains only its ID and resumes under the original account', async () => {
      cancelReachable = false;
      const file = page.locator('.profile-avatar-actions input');
      await file.setInputFiles({name:'large.gif', mimeType:'image/gif', buffer:Buffer.from('GIF89a')});
      await page.waitForFunction(() => window.__uploadIds.length === 2);
      const id = posts.at(-1), start = operations.length;
      await page.locator('.avatar-upload-indicator').tap();
      const inspected = page.waitForResponse(r => r.url().endsWith('/operations/'+id) && r.request().method() === 'GET');
      await page.getByRole('button', {name:'取消上传', exact:true}).tap();
      await inspected;
      assert.deepEqual(operations.slice(start), [{method:'DELETE',id}, {method:'GET',id}]);
      const record = await page.evaluate(async id => {
        const {storageDatabase} = await import('/Src/StorageDatabase.ts');
        const db = await storageDatabase;
        return await new Promise(resolve => {
          const store = db.transaction('spaces').objectStore('spaces');
          const cursor = store.openCursor(), items = [];
          cursor.onsuccess = () => {
            const item = cursor.result;
            if (!item) return resolve(items);
            if (item.value?.requestId === id) items.push({key:item.key, value:item.value});
            item.continue();
          };
        });
      }, id);
      assert.equal(record.length, 1);
      assert.equal(record[0].value.requestId, id);
      assert.equal(record[0].value.restoreEpoch, '1');
      assert.deepEqual(Object.keys(record[0].value).sort(), ['namespace','requestId','restoreEpoch']);
      assert(record[0].key.includes(record[0].value.namespace));
      activeSession = {...originalSession, familyId:randomUUID(), deviceId:randomUUID(), user:{...originalSession.user,id:randomUUID(),username:'second_actor'}};
      await page.route('**/api/auth/context', route => route.fulfill({json:activeSession}));
      await page.evaluate(async () => (await import('/Src/AuthSession.ts')).clearPublicAuth());
      await page.reload();
      await page.locator('.conversation-row').first().waitFor();
      const prior = operations.length;
      await page.evaluate(() => window.dispatchEvent(new Event('online')));
      await page.locator('.rail-bottom .me-avatar').tap();
      await page.getByText('@second_actor').waitFor();
      assert.equal(operations.length, prior);
      activeSession = {...originalSession, familyId:randomUUID(), deviceId:randomUUID()};
      await page.evaluate(async () => (await import('/Src/AuthSession.ts')).clearPublicAuth());
      const pendingAgain = page.waitForResponse(r => r.url().endsWith('/operations/'+id) && r.request().method() === 'GET');
      await page.reload();
      await pendingAgain;
      await page.locator('.conversation-row').first().waitFor();
      cancelReachable = true;
      const cancelled = page.waitForResponse(r => r.url().endsWith('/operations/'+id) && r.request().method() === 'DELETE' && r.ok());
      await page.evaluate(() => window.dispatchEvent(new Event('online')));
      await cancelled;
      await page.waitForFunction(async key => {
        const {storageDatabase} = await import('/Src/StorageDatabase.ts');
        const db = await storageDatabase;
        return await new Promise(resolve => {
          const read = db.transaction('spaces').objectStore('spaces').getKey(key);
          read.onsuccess = () => resolve(read.result === undefined);
        });
      }, record[0].key);
      assert.equal(posts.filter(post => post === id).length, 1);
    });
  } finally { await context.close(); }
};
