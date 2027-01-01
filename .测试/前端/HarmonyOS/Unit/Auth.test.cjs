const test=require('node:test');const assert=require('node:assert/strict');
const {AuthRules,Isolation,ApiFailure}=require(process.env.JOBS_IM_HARMONY_HOST_MODELS);const {AuthCoordinator}=require(process.env.JOBS_IM_HARMONY_HOST_AUTH);
const c={base:'https://instance.example.test',caPath:'',profile:'11111111-1111-4111-8111-111111111111',deployment:'22222222-2222-4222-8222-222222222222',epoch:'1'};
const user={id:'33333333-3333-4333-8333-333333333333',username:'alice',displayName:'Alice'};
let serial=0;const id=()=>`44444444-4444-4444-8444-${String(++serial).padStart(12,'0')}`;
const response=(request,generation='1',device=id(),family=id())=>({token:'AT-'+request+'-'+generation,refreshToken:'RT-'+request+'-'+generation,user,deviceId:device,restoreEpoch:'1',sourceContextId:'personal',familyId:family,refreshGeneration:generation,accessExpiresAt:'2026-11-15T12:15:00.123456789Z',idleExpiresAt:'2026-12-15T12:00:00.123456789Z',absoluteExpiresAt:'2027-02-13T12:00:00.123456789Z'});
function gate(){let release;const promise=new Promise(r=>release=r);return {promise,release};}
function fixture(shared){const data=shared||{state:new Map(),secure:new Map(),frozen:[],events:[]};let valid=true,view,latest,handler,failSave=false,failCommit=false,removeHook;
 const key=(s,k)=>s+'::'+k;const calls=[];let boot={deploymentId:c.deployment,protocolVersion:'1',restoreEpoch:'1',features:{auth_refresh:true,auth_retirement_chain:true}};
 const ports={current:()=>valid,read:async(s,k)=>data.state.get(key(s,k))||'',write:async(s,rows)=>{for(const r of rows)data.state.set(key(s,r.key),r.value);},commit:async(s,old,next,rows)=>{if(failCommit){failCommit=false;throw Error('fixture commit failure');}for(const n of old)if(n!==next)data.frozen.push(n);for(const r of rows)data.state.set(key(s,r.key),r.value);},freeze:async(ns,reason)=>data.frozen.push(ns),load:async(alias)=>{data.events.push('load');return data.secure.get(alias)||'';},save:async(alias,value)=>{if(failSave)throw Error('fixture secure failure');assert.ok(Buffer.byteLength(value)<1024);data.events.push('save:'+alias);data.secure.set(alias,value);},remove:async(alias)=>{data.events.push('remove:'+alias);if(removeHook)await removeHook(alias);data.secure.delete(alias);},bootstrap:async()=>boot,send:async(path,body)=>{const q=JSON.parse(body);calls.push({path,q});if(handler)return handler(path,q);if(path==='/auth/refresh'){latest=response(q.requestId,AuthRules.next(latest.refreshGeneration),latest.deviceId,latest.familyId);}else latest=response(q.requestId);return latest;},context:async(token)=>({user,deviceId:latest?.deviceId||view?.deviceId||'',restoreEpoch:'1'}),logout:async()=>{},nonce:id,publish:(pair,u)=>{view=pair;},features:()=>{}};
 const coordinator=new AuthCoordinator(c,ports);return {coordinator,ports,data,calls,get view(){return view},get latest(){return latest},set latest(x){latest=x},set handler(x){handler=x},set valid(x){valid=x},set failSave(x){failSave=x},set failCommit(x){failCommit=x},set removeHook(x){removeHook=x},set boot(x){boot=x}};
}
async function login(f){await f.coordinator.authenticate('login','alice','fixture-proof-long','',id(),false);return f.view;}
test('compact complete pair keeps precise generation and all context fields',()=>{const a=AuthRules.pair(response(id(),'9007199254740993'),c,id());const text=AuthRules.encode(a);assert.deepEqual(AuthRules.decode(text),a);assert.ok(Buffer.byteLength(text)<1024);const b={...a,generation:AuthRules.next(a.generation),token:'next-at',refreshToken:'next-rt'};AuthRules.rotate(b,a);assert.equal(b.generation,'9007199254740994');assert.equal(AuthRules.namespace(a),AuthRules.namespace(b));assert.throws(()=>AuthRules.decode('legacy-bearer-secret'),e=>e.message==='INVALID_AUTH_PAIR');assert.throws(()=>AuthRules.rotate({...b,deviceId:id()},a));});
test('concurrent expired requests consume one original RT',async()=>{const f=fixture(),before=await login(f);const stamp=f.coordinator.stamp();const values=await Promise.all([f.coordinator.refresh(before.token,stamp),f.coordinator.refresh(before.token,stamp),f.coordinator.refresh(before.token,stamp)]);assert.equal(new Set(values).size,1);assert.equal(f.calls.filter(x=>x.path==='/auth/refresh').length,1);assert.equal(f.view.generation,'2');assert.equal(f.view.deviceId,before.deviceId);assert.equal(f.view.familyId,before.familyId);for(const value of f.data.state.values()){assert.ok(!value.includes(before.refreshToken));assert.ok(!value.includes(f.view.refreshToken));}});
test('unknown refresh survives coordinator reconstruction and never reuses old RT',async()=>{const f=fixture(),before=await login(f);f.handler=async()=>{throw Error('lost response');};await assert.rejects(f.coordinator.refresh(before.token,f.coordinator.stamp()),/AUTH_REAUTH_REQUIRED/);assert.equal(f.view,undefined);assert.equal(f.calls.filter(x=>x.path==='/auth/refresh').length,1);const restored=fixture(f.data);restored.latest=f.latest;await assert.rejects(restored.coordinator.restore(),/AUTH_REAUTH_REQUIRED/);assert.equal(restored.calls.length,0);});
test('secure store failure never publishes the issued credential pair',async()=>{const f=fixture();f.failSave=true;await assert.rejects(login(f),/fixture secure failure/);assert.equal(f.view,undefined);assert.equal(f.data.secure.size,0);for(const value of f.data.state.values())assert.ok(!value.includes('fixture-proof-long'));});
test('unknown initial request keeps original ID/body and rejects changed proof before send',async()=>{const f=fixture();f.handler=async()=>{throw Error('lost response');};const original=id();await assert.rejects(f.coordinator.authenticate('login','alice','original-proof-long','123456',original,false));await assert.rejects(f.coordinator.authenticate('login','alice','original-proof-long','123456',id(),false));assert.deepEqual(f.calls[0],f.calls[1]);await assert.rejects(f.coordinator.authenticate('login','alice','changed-proof-long','654321',id(),false),/ORIGINAL_AUTHENTICATION_PROOF_CHANGED/);assert.equal(f.calls.length,2);for(const value of f.data.state.values())assert.ok(!value.includes('original-proof-long'));});
test('new current proof freezes a complete unknown ancestor closure without changing old body',async()=>{const f=fixture();const ids=[id(),id(),id()];let n=0;f.handler=async(path,q)=>{if(++n<3)throw Error('lost');return response(q.requestId);};for(let i=0;i<3;i++){const p=f.coordinator.authenticate('login','alice','proof-'+i,'code-'+i,ids[i],i>0);if(i<2)await assert.rejects(p);else await p;}assert.deepEqual(f.calls[1].q.previousRequestIds,[ids[0]]);assert.deepEqual(f.calls[2].q.previousRequestIds,[ids[0],ids[1]]);assert.equal(f.calls[2].q.previousRequestId,ids[1]);assert.equal(f.calls[0].q.previousRequestIds,undefined);assert.ok(f.view);});
test('late failure of original authentication cannot clear its verified successor',async()=>{const f=fixture(),held=gate();let first=true;f.handler=async(path,q)=>{if(first){first=false;await held.promise;throw Error('late old failure');}return response(q.requestId);};const original=f.coordinator.authenticate('login','alice','first-proof','',id(),false);await new Promise(r=>setImmediate(r));await f.coordinator.authenticate('login','alice','new-proof','',id(),true);const current=f.view;held.release();await assert.rejects(original);assert.equal(f.view.token,current.token);});
test('late old logout cannot erase a newly authenticated family',async()=>{const f=fixture();await login(f);const held=gate();f.ports.logout=async()=>held.promise;const oldLogout=f.coordinator.logout();await new Promise(r=>setImmediate(r));await f.coordinator.authenticate('login','alice','new-proof','',id(),false);const current=f.view;held.release();await oldLogout;assert.equal(f.view.token,current.token);});
test('secured pair plus interrupted RDB handoff resumes with no new authentication',async()=>{const f=fixture();f.failCommit=true;await assert.rejects(login(f),/fixture commit failure/);assert.equal(f.view,undefined);const restored=fixture(f.data);restored.latest=f.latest;await restored.coordinator.restore();assert.equal(restored.view.token,f.latest.token);assert.equal(restored.calls.length,0);});
test('missing live auth capability stops before secret reads or HTTP auth',async()=>{const f=fixture();f.boot={deploymentId:c.deployment,protocolVersion:'1',restoreEpoch:'1',features:{}};await assert.rejects(login(f),/AUTH_REFRESH_UNSUPPORTED/);assert.equal(f.calls.length,0);assert.equal(f.data.events.length,0);});

test('late cold-start context must not clear a newer authenticated device',async()=>{const f=fixture();const first=await login(f);const restored=fixture(f.data);restored.latest=f.latest;const held=gate();let entered=false;restored.ports.context=async()=>{entered=true;await held.promise;return {user,deviceId:first.deviceId,restoreEpoch:'1'};};const pendingRestore=restored.coordinator.restore();for(let i=0;i<50&&!entered;i++)await new Promise(r=>setImmediate(r));assert.ok(entered);await restored.coordinator.authenticate('login','alice','new-proof','',id(),false);const newest=restored.view;held.release();await assert.rejects(pendingRestore);assert.equal(restored.view?.token,newest.token);});

test('password-change unknown blocks ordinary bearer and refresh across reconstruction without deleting the original pair', async () => {
 const f=fixture(), original=await login(f), scope=Isolation.namespace(c.profile,c.deployment,'__auth__',false,c.epoch,'metadata','personal');
 await f.ports.write(scope,[{key:'password-change:'+original.familyId,value:id()}]); f.coordinator.passwordPause(original.familyId,true);
 await assert.rejects(f.coordinator.before(f.coordinator.stamp()),/PASSWORD_CHANGE_RESULT_UNKNOWN/);
 await assert.rejects(f.coordinator.refresh(original.token,f.coordinator.stamp()),/PASSWORD_CHANGE_RESULT_UNKNOWN/);
 assert.equal(f.calls.filter(x=>x.path==='/auth/refresh').length,0);
 const restored=fixture(f.data); restored.latest=f.latest; restored.ports.context=async()=>{throw Error('must not query business context');};
 await restored.coordinator.restore(); assert.equal(restored.view,undefined); assert.equal(restored.coordinator.passwordOwner().familyId,original.familyId);
});
test('old password marker cannot pause or erase a later independent family', async () => {
 const f=fixture(), original=await login(f), scope=Isolation.namespace(c.profile,c.deployment,'__auth__',false,c.epoch,'metadata','personal');
 await f.ports.write(scope,[{key:'password-change:'+original.familyId,value:id()}]); f.coordinator.passwordPause(original.familyId,true);
 await f.coordinator.authenticate('login','alice','fixture-proof-long','',id(),false);
 assert.notEqual(f.view.familyId,original.familyId); assert.equal(await f.coordinator.before(f.coordinator.stamp()),f.view.token);
 f.coordinator.passwordPause(original.familyId,true); assert.equal(await f.coordinator.before(f.coordinator.stamp()),f.view.token);
});

test('account-deletion unknown blocks ordinary bearer and refresh across reconstruction without deleting the original pair', async () => {
 const f=fixture(), original=await login(f), scope=Isolation.namespace(c.profile,c.deployment,'__auth__',false,c.epoch,'metadata','personal');
 await f.ports.write(scope,[{key:'account-deletion:'+original.familyId,value:id()}]); f.coordinator.deletionPause(original.familyId,true);
 await assert.rejects(f.coordinator.before(f.coordinator.stamp()),/PASSWORD_CHANGE_RESULT_UNKNOWN/);
 await assert.rejects(f.coordinator.refresh(original.token,f.coordinator.stamp()),/PASSWORD_CHANGE_RESULT_UNKNOWN/);
 assert.equal(f.calls.filter(x=>x.path==='/auth/refresh').length,0);
 const restored=fixture(f.data); restored.latest=f.latest; restored.ports.context=async()=>{throw Error('must not query business context');};
 await restored.coordinator.restore(); assert.equal(restored.view,undefined); assert.equal(restored.coordinator.passwordOwner().familyId,original.familyId);
});
test('old deletion marker cannot pause or erase a later independent family', async () => {
 const f=fixture(), original=await login(f), scope=Isolation.namespace(c.profile,c.deployment,'__auth__',false,c.epoch,'metadata','personal');
 await f.ports.write(scope,[{key:'account-deletion:'+original.familyId,value:id()}]); f.coordinator.deletionPause(original.familyId,true);
 await f.coordinator.authenticate('login','alice','fixture-proof-long','',id(),false);
 assert.notEqual(f.view.familyId,original.familyId); assert.equal(await f.coordinator.before(f.coordinator.stamp()),f.view.token);
 f.coordinator.deletionPause(original.familyId,true); assert.equal(await f.coordinator.before(f.coordinator.stamp()),f.view.token);
});

function accountsFixture(shared) {
 const f=fixture(shared);
 const bob={id:'55555555-5555-4555-8555-555555555555',username:'bob',displayName:'Bob'};
 f.ports.savedBindings=async scope=>Array.from(f.data.state.entries())
   .filter(([key])=>key.startsWith(scope+'::binding:')).map(([,value])=>value);
 f.handler=async(path,q)=>({
   ...response(q.requestId),
   user:q.username==='bob'?bob:user,
   accessExpiresAt:'2035-11-15T12:15:00Z',
   idleExpiresAt:'2035-12-15T12:00:00Z',
   absoluteExpiresAt:'2036-02-13T12:00:00Z'
 });
 f.ports.context=async token=>{
   const pair=Array.from(f.data.secure.values()).map(value=>AuthRules.decode(value)).find(item=>item.token===token);
   if(!pair) throw new ApiFailure(401,'SESSION_REVOKED');
   return {user:pair.username==='bob'?bob:user,deviceId:pair.deviceId,restoreEpoch:'1'};
 };
 return f;
}

test('failed second account authentication leaves the active family and cold restore intact',async()=>{
 const f=accountsFixture(),alice=await login(f);
 f.handler=async()=>{throw Error('lost second account reply');};
 await assert.rejects(f.coordinator.authenticate('login','bob','bob-proof','',id(),false),/lost second account/);
 assert.equal(f.view.familyId,alice.familyId);
 assert.equal(f.coordinator.canReturn(alice.familyId),true);
 assert.equal(await f.coordinator.before(f.coordinator.stamp()),alice.token);
 const reopened=accountsFixture(f.data);
 await reopened.coordinator.restore();
 assert.equal(reopened.view.familyId,alice.familyId);
});

test('saved switch verifies the target before publish and refuses stale results after removal',async()=>{
 const f=accountsFixture(),alice=await login(f);
 await f.coordinator.authenticate('login','bob','bob-proof','',id(),false);
 const bob=f.view;
 const verified=f.ports.context;
 f.ports.context=async()=>{throw new ApiFailure(401,'SESSION_REVOKED');};
 await assert.rejects(f.coordinator.switchAccount('alice'),/SESSION_REVOKED/);
 assert.equal(f.view.familyId,bob.familyId);
 f.ports.context=verified;
 await f.coordinator.switchAccount('alice');
 assert.equal(f.view.familyId,alice.familyId);
 await f.coordinator.switchAccount('bob');
 const held=gate(),started=gate();
 f.ports.context=async token=>{const context=await verified(token);started.release();await held.promise;return context;};
 const switching=f.coordinator.switchAccount('alice');
 await started.promise;
 await f.coordinator.removeSavedAccount('alice');
 held.release();
 await assert.rejects(switching,/AUTH_REAUTH_REQUIRED/);
 assert.equal(f.view.familyId,bob.familyId);
 assert.deepEqual((await f.coordinator.savedAccounts()).map(account=>account.username),['bob']);
 assert.equal(f.data.secure.has(AuthRules.pointer(alice).alias),false);
});

test('current logout clears only its saved entry and keeps cold start signed out',async()=>{
 const f=accountsFixture(),alice=await login(f);
 await f.coordinator.authenticate('login','bob','bob-proof','',id(),false);
 const bob=f.view,logoutTokens=[];
 f.ports.logout=async token=>{logoutTokens.push(token);};
 await f.coordinator.logout();
 assert.deepEqual(logoutTokens,[bob.token]);
 assert.deepEqual((await f.coordinator.savedAccounts()).map(account=>account.username),['alice']);
 assert.equal(f.coordinator.canReturn(bob.familyId),false);
 assert.equal(f.data.secure.has(AuthRules.pointer(alice).alias),true);
 assert.equal(f.data.secure.has(AuthRules.pointer(bob).alias),false);
 const reopened=accountsFixture(f.data);
 await reopened.coordinator.restore();
 assert.equal(reopened.view,undefined);
});

test('registration transmits optional captcha but never persists the answer', async () => {
  for (const image of ['', 'synthetic-image']) {
    const f = fixture();
    await f.coordinator.authenticate('register', 'alice', 'fixture-registration', '', id(), false, image, '00019');
    assert.equal(f.calls[0].q.emailProof, undefined);
    assert.equal(f.calls[0].q.captchaId, image || undefined);
    assert.equal(f.calls[0].q.captchaCode, image ? '00019' : undefined);
    assert.ok(!JSON.stringify([...f.data.state.values()]).includes('captchaCode'));
  }
});
test('rejected captcha is not recorded as an unresolved registration', async () => {
  const f = fixture();
  f.handler = async () => { throw new ApiFailure(400, 'CAPTCHA_INVALID'); };
  await assert.rejects(f.coordinator.authenticate('register', 'alice', 'fixture-registration', '', id(), false, 'image', '16234'));
  assert.ok(!(await f.coordinator.pending('alice')));
});

const { ContactVerification } = require(require('node:path').join(require('node:path').dirname(process.env.JOBS_IM_HARMONY_HOST_MODELS), 'ContactVerification.js'));
test('international phone regions preserve local edits, shared calling codes, saved values and pasted numbers', () => {
  const { PhoneDirectory } = require(require('node:path').join(require('node:path').dirname(process.env.JOBS_IM_HARMONY_HOST_MODELS), 'PhoneDirectory.js'));
  assert.equal(PhoneDirectory.regions.length, 245);
  assert.equal(new Set(PhoneDirectory.regions.map(row => row.iso)).size, 245);
  const china = PhoneDirectory.initial('');
  assert.equal(china.iso, 'CN');
  assert.equal(china.flag, '🇨🇳');
  assert.equal(china.dial, '+86');
  for (const query of ['中国', 'China', 'CN', '+86', 'Chine']) assert.ok(china.matches(query, 'Chine'));
  assert.ok(!china.matches('US', 'Chine'));
  for (const row of PhoneDirectory.regions) {
    assert.match(row.callingDigits, /^[1-9][0-9]{0,2}$/);
    const draft = PhoneDirectory.parse(row.dial + '123456789', row);
    assert.equal(draft.region.iso, row.iso);
    assert.equal(draft.local, '123456789');
    assert.equal(PhoneDirectory.full(draft.region, draft.local), row.dial + '123456789');
  }
  const us = PhoneDirectory.parse('+1 (202) 555-0123', china);
  assert.equal(us.region.iso, 'US');
  assert.equal(PhoneDirectory.full(us.region, us.local), '+12025550123');
  assert.equal(PhoneDirectory.parse('+12025550123', PhoneDirectory.initial('ca')).region.iso, 'CA');
  const uk = PhoneDirectory.parse('0044 7700 900123', china);
  assert.equal(PhoneDirectory.full(uk.region, uk.local), '+447700900123');
  assert.equal(PhoneDirectory.full(china, '13800000000'), '+8613800000000');
  assert.equal(PhoneDirectory.full(china, ''), '');
  assert.equal(PhoneDirectory.full(china, PhoneDirectory.parse('00999000000', china).local), '');
});
test('SMS recovery requires live service, cooldown and equal-length hint handling', () => {
  assert.equal(ContactVerification.smsRecovery(false, false), false);
  assert.equal(ContactVerification.smsRecovery(true, false), false);
  assert.equal(ContactVerification.smsRecovery(false, true), false);
  assert.equal(ContactVerification.smsRecovery(true, true), true);
  assert.equal(ContactVerification.seconds(60099,99),60);
  assert.equal(ContactVerification.seconds(60099,60098),1);
  assert.equal(ContactVerification.seconds(60099,60099),0);
  assert.ok(ContactVerification.matches('jobs@example.com','j***@example.com'));
  assert.ok(!ContactVerification.matches('jobs@other.com','j***@example.com'));
  assert.ok(!ContactVerification.matches('jobs@example.com','j**@example.com'));
  assert.ok(ContactVerification.matches('+12025550123','+1********23'));
  assert.ok(ContactVerification.validCode('试用 x', true));
  assert.ok(!ContactVerification.validCode('text', false));
  assert.ok(ContactVerification.validCode('000001', false));
});

test('registration uses service minimum, NFC and common-password errors in every locale', () => {
  const validate = ContactVerification.passwordError;
  assert.equal(validate('a'.repeat(14), 15), 'rule');
  assert.equal(validate('Case'.repeat(4), 15), '');
  assert.equal(validate('PASSWORDpassword', 15), 'weak');
  assert.equal(validate('a'.repeat(129), 4), 'rule');
  assert.equal(validate('e\u0301'.repeat(3), 4), 'rule');
  assert.equal(validate('📩'.repeat(4), 4), '');
  for (const locale of Object.keys(ContactVerification.rows)) {
    for (const key of ContactVerification.keys) assert.ok(ContactVerification.text(locale, key));
  }
});
test('profile shows verified entries once and leaves saved entries unverified', () => {
  const entries = ContactVerification.entries('email', ['test@EXAMPLE.com','new@example.com'], [{value:'test@example.com'}]);
  assert.deepEqual(entries.map(item => item.verified), [true, false]);
});

test('matching invalid pairs also flag the confirmation field', () => {
  const validate = ContactVerification.confirmationError;
  assert.equal(validate('short', 'short', 15), 'rule');
  assert.equal(validate('short', 'other', 15), 'mismatch');
  assert.equal(validate('passwordpassword', 'passwordpassword', 15), 'weak');
  assert.equal(validate('é'.repeat(15), 'e\u0301'.repeat(15), 15), '');
});
