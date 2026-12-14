#!/usr/bin/env python3
"""Real HTTPS integration for private canonical avatars and minimal reports.
Creates named test accounts only. An optional private administrator fixture adds
step-up governance checks without printing credentials or authenticator codes.
"""
import argparse,base64,concurrent.futures,hashlib,hmac,json,os,pathlib,secrets,ssl,struct,subprocess,time,urllib.error,urllib.request,uuid,zlib
import threading

parser=argparse.ArgumentParser();parser.add_argument('--environment-file',required=True);parser.add_argument('--admin-fixture');parser.add_argument('--video-fixture');args=parser.parse_args()
info=json.loads(pathlib.Path(args.environment_file).read_text());base=info['serverURL'];ctx=ssl.create_default_context(cafile=info['caPath']);checks=0;tokens=[]
def call(method,path,body=None,token=None,expect=200,raw=None,headers=None):
 global checks
 h={'Content-Type':'application/json'}
 if token:h['Authorization']='Bearer '+token
 if headers:h.update(headers)
 request=urllib.request.Request(base+path,data=raw if raw is not None else(None if body is None else json.dumps(body).encode()),method=method,headers=h)
 try:
  with urllib.request.urlopen(request,context=ctx,timeout=25) as response:status=response.status;data=response.read()
 except urllib.error.HTTPError as error:status=error.code;data=error.read()
 accepted=expect if isinstance(expect,tuple) else(expect,)
 assert status in accepted,(method,path,status,'unexpected response redacted');checks+=1
 return (json.loads(data) if data and not(headers or{}).get('X-Expect-Binary') else data) if data else None
def binary(path,token,expect=200):
 global checks
 request=urllib.request.Request(base+path,headers={'Authorization':'Bearer '+token})
 try:
  with urllib.request.urlopen(request,context=ctx,timeout=15) as response:status=response.status;data=response.read();content_type=response.headers.get('Content-Type')
 except urllib.error.HTTPError as error:status=error.code;data=b'';content_type=''
 assert status==expect,(path,status,'binary response redacted');checks+=1;return data,content_type
def png(rgb):
 def chunk(kind,data):return struct.pack('>I',len(data))+kind+data+struct.pack('>I',zlib.crc32(kind+data)&0xffffffff)
 return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',200,100,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(b''.join(b'\0'+bytes(rgb)*200 for _ in range(100))))+chunk(b'IEND',b'')
def avatar_multipart(image,version,operation):
 boundary='JobsIMAvatar'+secrets.token_hex(12);operation=operation or str(uuid.uuid4())
 fields=b''.join(b'--'+boundary.encode()+b'\r\nContent-Disposition: form-data; name="'+name.encode()+b'"\r\n\r\n'+value.encode()+b'\r\n' for name,value in [('requestId',operation),('expectedVersion',version)])
 raw=fields+b'--'+boundary.encode()+b'\r\nContent-Disposition: form-data; name="file"; filename="static.png"\r\nContent-Type: image/png\r\n\r\n'+image+b'\r\n--'+boundary.encode()+b'--\r\n'
 return raw, {'Content-Type':'multipart/form-data; boundary='+boundary}
def upload(token,image,version,operation=None,expect=200):
 raw,headers=avatar_multipart(image,version,operation)
 return call('POST','/api/me/avatar',token=token,raw=raw,headers=headers,expect=expect)
def upload_with_paused_body(token,image,version,operation,sending,release,expect=409):
 raw,headers=avatar_multipart(image,version,operation)
 def chunks():
  split=len(raw)//2
  yield raw[:split]
  sending.set()
  assert release.wait(10),'Timed out waiting to finish the synthetic upload'
  yield raw[split:]
 return call('POST','/api/me/avatar',token=token,raw=chunks(),headers=headers,expect=expect)
def upload_report_evidence(session,name,data,expected_status=200):
 boundary='JobsIMReport'+secrets.token_hex(12)
 fields={
  'requestId':str(uuid.uuid4()),
  'userId':session['user']['id'],
  'deviceId':session['deviceId'],
  'familyId':session['familyId'],
  'restoreEpoch':session['restoreEpoch'],
  'name':name,
  'size':str(len(data)),
  'sha256':hashlib.sha256(data).hexdigest(),
 }
 raw=bytearray()
 for key,value in fields.items():
  raw.extend(f'--{boundary}\r\nContent-Disposition: form-data; name="{key}"\r\n\r\n{value}\r\n'.encode())
 raw.extend(f'--{boundary}\r\nContent-Disposition: form-data; name="file"; filename="{name}"\r\nContent-Type: application/octet-stream\r\n\r\n'.encode())
 raw.extend(data)
 raw.extend(f'\r\n--{boundary}--\r\n'.encode())
 token=session['token']
 result=call('POST','/api/reports/evidence',token=token,raw=bytes(raw),
  headers={'Content-Type':'multipart/form-data; boundary='+boundary},expect=expected_status)
 if expected_status==200:
  assert result['uploadState']=='committed' and result['sha256']==fields['sha256']
  assert call('POST','/api/reports/evidence/upload-results',fields,token)==result
 return result
def mixed_report_evidence(owner,other,video):
 # Complete GIF89a with two independent red and blue frames.
 animated=base64.b64decode('R0lGODlhAgACAAAAACH/C05FVFNDQVBFMi4wAwEAAAAh+QQACAAAACwAAAAAAgACAID/AAAAAP8CAoRRACH5BAAIAAAALAAAAAACAAIAgP8AAAAA/wICjFMAOw==')
 evidence_path='/api/reports/evidence'
 token=owner['token']
 other_token=other['token']
 caps=call('GET',evidence_path+'/capabilities',token=token)
 assert caps['maxImageBytes']==str(20<<20) and caps['maxVideoBytes']==str(64<<20)
 materials=[
  ('static.png','image/png',png((20,45,100))),
  ('animation.gif','image/gif',animated),
  ('movie.mp4','video/mp4',video),
 ]
 originals={}
 for name,mime,data in materials:
  created=upload_report_evidence(owner,name,data)
  object_id=created['id']
  assert created['contentType']==mime and created['url']==evidence_path+'/'+object_id
  assert binary(created['url'],token)==(data,mime)
  binary(created['url'],other_token,404)
  binary('/api/media/'+object_id,token,404)
  originals[object_id]=(data,mime)
 rejected=upload_report_evidence(owner,'truncated.gif',animated[:-1],400)
 assert rejected['error']['code']=='INVALID_GIF'
 payload={'targetType':'user','targetId':other['user']['id'],'reason':'Selected static, animated and video evidence',
  'requestId':str(uuid.uuid4()),'evidenceIds':list(originals)}
 report=call('POST','/api/reports',payload,token)
 assert call('POST','/api/reports',payload,token)==report
 report_path='/api/reports/'+report['id']
 items=call('GET',report_path,token=token)['evidence']
 assert len(items)==len(materials)
 for item in items:
  data,mime=originals[item['id']]
  assert item['available'] and item['contentType']==mime and item['sha256']==hashlib.sha256(data).hexdigest()
  assert binary(item['url'],token)==(data,mime)
 call('GET',report_path,token=other_token,expect=404)
 stolen=dict(payload,targetId=owner['user']['id'],requestId=str(uuid.uuid4()))
 call('POST','/api/reports',stolen,other_token,404)
 return report['id'],originals
def jpeg_size(data):
 assert data[:2]==b'\xff\xd8';p=2
 while p+4<=len(data):
  if data[p]!=255:p+=1;continue
  marker=data[p+1];length=int.from_bytes(data[p+2:p+4],'big')
  if marker in (192,193,194):return int.from_bytes(data[p+7:p+9],'big'),int.from_bytes(data[p+5:p+7],'big')
  p+=2+length
 raise AssertionError('Canonical JPEG dimensions missing')
suffix=secrets.token_hex(4);password='Avatar test credential '+secrets.token_hex(10)
def register(prefix):
 result=call('POST','/api/auth/register',{'username':prefix+suffix,'password':password,'requestId':str(uuid.uuid4()),'deviceName':'avatar-reports-integration'});tokens.append(result['token']);return result
try:
 boot=call('GET','/api/bootstrap');a=register('avatar_a');b=register('avatar_b');c=register('avatar_c');at,bt,ct=a['token'],b['token'],c['token']
 me=call('GET','/api/me',token=at);version=me.get('profileVersion','1');operation=str(uuid.uuid4())
 # Cancel during multipart streaming, before the owner can reserve the original operation.
 stopping = str(uuid.uuid4())
 path = '/api/me/avatar/operations/' + stopping
 body_started, finish_body = threading.Event(), threading.Event()
 with concurrent.futures.ThreadPoolExecutor(max_workers=1) as pool:
  delayed = pool.submit(upload_with_paused_body, at, png((10,30,40)), version, stopping,
                        body_started, finish_body, 200)
  try:
   assert body_started.wait(5)
   cancelled = call('DELETE', path, token=at)
   assert cancelled['status'] == 'cancelled' and cancelled['operationId'] == stopping
  finally:
   finish_body.set()
  assert delayed.result(timeout=20)['status'] == 'cancelled'
 assert call('DELETE', path, token=at) == cancelled
 assert call('GET', '/api/me', token=at)['profileVersion'] == version
 call('GET', path, token=bt, expect=404)
 assert upload(bt, png((10,30,40)), b['user'].get('profileVersion','1'), stopping)['status'] == 'applied'
 assert call('GET', path, token=at)['status'] == 'cancelled'
 first=upload(at,png((220,40,30)),version,operation);assert first['status']=='applied' and first['current'];user=first['user'];url=user['avatarURL'];thumbnail=user['avatarThumbnailURL']
 assert call('DELETE','/api/me/avatar/operations/'+operation,token=at) == first
 data,cty=binary(url,at);assert cty=='image/jpeg' and jpeg_size(data)==(512,512)
 tiny,_=binary(thumbnail,at);assert jpeg_size(tiny)==(128,128)
 assert upload(at,png((220,40,30)),version,operation)['result']==first['result']
 upload(at,png((30,40,220)),version,operation,409)
 binary(url,bt,403);binary(url,ct,403)
 request=call('POST','/api/contacts/requests',{'userId':b['user']['id'],'requestId':str(uuid.uuid4())},at);call('POST','/api/contacts/requests/'+request['id']+'/accept',{},bt);binary(url,bt)
 c_request=call('POST','/api/contacts/requests',{'userId':c['user']['id'],'requestId':str(uuid.uuid4())},at);call('POST','/api/contacts/requests/'+c_request['id']+'/accept',{},ct)
 group=call('POST','/api/conversations',{'kind':'group','title':'Avatar report ACL '+suffix,'memberIds':[c['user']['id']],'requestId':str(uuid.uuid4())},at);call('DELETE','/api/contacts/'+c['user']['id'],token=at);binary(url,ct)
 call('PUT','/api/blocks/'+b['user']['id'],{},at);binary(url,bt,403)
 # Generic chat media routes must not bypass the profile visibility contract.
 binary('/api/media/'+url.rsplit('/',1)[-1],at,404)
 cancelled=str(uuid.uuid4());upload(at,b'not an image',user['profileVersion'],cancelled,400)
 assert call('GET','/api/me/avatar/operations/'+cancelled,token=at)['status']=='cancelled';assert call('GET','/api/me',token=at)['avatarURL']==url
 second=upload(at,png((20,50,230)),user['profileVersion']);assert second['current'] and second['user']['avatarURL']!=url
 original=call('GET','/api/me/avatar/operations/'+operation,token=at);assert original['status']=='applied' and not original['current'] and original['result']==first['result']
 history_path='/api/me/avatar/history'
 old_id=first['result']['avatarId']
 second_id=second['result']['avatarId']
 history=call('GET',history_path,token=at)['items']
 assert [item['id'] for item in history]==[second_id,old_id]
 assert history[0]['current'] and not history[1]['current'] and history[1]['avatarThumbnailURL']==thumbnail
 assert call('GET',history_path,token=ct)['items']==[]
 assert binary(url,at)[0]==data and binary(thumbnail,at)[0]==tiny
 binary(url,ct,404);binary(thumbnail,ct,404)
 assert call('PUT',history_path+'/'+old_id,{'expectedVersion':second['user']['profileVersion']},at)=={'selected':True}
 assert call('PUT',history_path+'/'+old_id,{'expectedVersion':second['user']['profileVersion']},at)=={'selected':True}
 first_again=call('GET','/api/me',token=at);assert first_again['avatarURL']==url
 assert call('GET',history_path,token=at)['items'][0]['id']==old_id
 assert binary(url,ct)[0]==data
 call('PUT',history_path+'/'+second_id,{'expectedVersion':second['user']['profileVersion']},at,409)
 other_profile=call('GET','/api/me',token=ct)
 call('PUT',history_path+'/'+second_id,{'expectedVersion':other_profile['profileVersion']},ct,404)
 assert call('PUT',history_path+'/'+second_id,{'expectedVersion':first_again['profileVersion']},at)=={'selected':True}
 call('DELETE',history_path+'/'+old_id,token=ct,expect=404)
 assert call('DELETE',history_path+'/'+old_id,token=at)=={'deleted':True}
 assert call('DELETE',history_path+'/'+old_id,token=at)=={'deleted':True}
 assert [item['id'] for item in call('GET',history_path,token=at)['items']]==[second_id]
 binary(url,at,404);binary(thumbnail,at,404)
 assert upload(at,png((220,40,30)),version,operation)['current'] is False
 call('GET','/api/me/avatar/operations/'+operation,token=bt,expect=404)
 parallel_id=str(uuid.uuid4());parallel_version=call('GET','/api/me',token=at)['profileVersion']
 with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:parallel=list(pool.map(lambda _:upload(at,png((30,180,70)),parallel_version,parallel_id),range(4)))
 assert all(x['status']=='applied' and x['result']==parallel[0]['result'] for x in parallel),'Concurrent retries must share the original successful publication'
 current_id=parallel[0]['result']['avatarId']
 assert call('DELETE',history_path+'/'+current_id,token=at)=={'deleted':True}
 assert not call('GET','/api/me',token=at).get('avatarURL')
 history=call('GET',history_path,token=at)['items']
 assert [item['id'] for item in history]==[second_id] and not history[0]['current']
 binary(parallel[0]['user']['avatarURL'],at,404)
 mixed_evidence=None
 if args.video_fixture:
  video=pathlib.Path(args.video_fixture).read_bytes();poster=png((30,60,200));prefix=b'JIMV1'+struct.pack('>I',len(poster))+poster
  version=call('GET','/api/me',token=at)['profileVersion']
  assert b'vide' in video
  upload(at,prefix+video.replace(b'vide',b'soun',1),version,expect=400)
  video_operation=str(uuid.uuid4())
  sending,release=threading.Event(),threading.Event()
  latest_name='Renamed while avatar was uploading'
  with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:
   paused=pool.submit(upload_with_paused_body,at,prefix+video,version,video_operation,sending,release)
   try:
    assert sending.wait(4),'The synthetic avatar upload did not begin'
    time.sleep(.2)
    location=pool.submit(call,'PUT','/api/me/location',{'region':'Chengdu','latitudeTenths':307,'longitudeTenths':1041},at)
    renamed=pool.submit(call,'PATCH','/api/me',{'displayName':latest_name},at)
    assert renamed.result(timeout=5)['displayName']==latest_name
    assert location.result(timeout=5)=={'enabled':True,'region':'Chengdu'}
    current=call('GET','/api/me',token=at)
    assert current['displayName']==latest_name and current['profileVersion']!=version
   finally:
    release.set()
   assert paused.result(timeout=10)['error']['code']=='VERSION_CONFLICT'
  call('GET','/api/me/avatar/operations/'+video_operation,token=at,expect=404)
  moving=upload(at,prefix+video,current['profileVersion'],video_operation)
  assert moving['current'] and moving['user']['displayName']==latest_name
  assert upload(at,prefix+video,current['profileVersion'],video_operation)['result']==moving['result']
  assert call('GET','/api/me/location',token=at)=={'enabled':True,'region':'Chengdu'}
  avatar=moving['user'];movie_id=moving['result']['avatarId']
  assert binary(avatar['avatarURL'],at)==(video,'video/mp4')
  assert jpeg_size(binary(avatar['avatarThumbnailURL'],at)[0])==(128,128)
  assert call('GET',history_path,token=at)['items'][0]['contentType']=='video/mp4'
  assert call('PUT',history_path+'/'+second_id,{'expectedVersion':avatar['profileVersion']},at)=={'selected':True}
  binary(avatar['avatarURL'],ct,404)
  assert call('DELETE',history_path+'/'+movie_id,token=at)=={'deleted':True}
  binary(avatar['avatarURL'],at,404)
  mixed_evidence=mixed_report_evidence(a,c,video)
 # Report only a currently authorized live source. No chat body is copied into the governance record.
 msg=call('POST','/api/conversations/'+group['id']+'/messages',{'clientMsgId':str(uuid.uuid4()),'type':'text','text':'explicit selected source','restoreEpoch':boot['restoreEpoch'],'sendAdmission':group['sendAdmission']},at)
 report_body={'targetType':'message','targetId':msg['id'],'reason':'User-selected report reason','requestId':str(uuid.uuid4())};report=call('POST','/api/reports',report_body,ct);assert call('POST','/api/reports',report_body,ct)['id']==report['id']
 call('POST','/api/reports',dict(report_body,reason='different'),ct,409)
 call('POST','/api/reports',dict(report_body,requestId=str(uuid.uuid4())),bt,403)
 own=call('GET','/api/reports',token=ct);assert any(x['id']==report['id'] for x in own['items']) and own['includesChatBodies'] is False
 assert not any(x['id']==report['id'] for x in call('GET','/api/reports',token=at)['items']);call('GET','/api/admin/reports',token=ct,expect=403)
 call('DELETE','/api/messages/'+msg['id'],token=at);call('POST','/api/reports',dict(report_body,requestId=str(uuid.uuid4())),ct,404)
 admin_checked=False
 if args.admin_fixture:
  admin=json.loads(pathlib.Path(args.admin_fixture).read_text());secret_text=pathlib.Path(admin['secretFile']).read_text().strip();secret=base64.b32decode(secret_text+'='*((-len(secret_text))%8))
  observed=subprocess.run([str(pathlib.Path(info['pgBin'])/'psql'),info['businessURL'],'-Atc',"SELECT last_accepted_step FROM auth.mfa_factors f JOIN auth.users u ON u.id=f.user_id WHERE u.username='admin'"],capture_output=True,text=True,check=True);last=int(observed.stdout.strip())
  def next_code():
   global last
   while last+1>int(time.time())//30+1:time.sleep(1)
   last=max(last+1,int(time.time())//30);digest=hmac.new(secret,struct.pack('>Q',last),hashlib.sha1).digest();offset=digest[-1]&15;return f'{(struct.unpack(">I",digest[offset:offset+4])[0]&0x7fffffff)%1000000:06d}'
  session=call('POST','/api/auth/login',{'username':admin['username'],'password':admin['password'],'requestId':str(uuid.uuid4()),'deviceName':'report-admin-regression','otp':next_code()});token=session['token'];tokens.append(token)
  visible=call('GET','/api/admin/reports',token=token);assert any(x['id']==report['id'] for x in visible['items']) and visible['includesChatBodies'] is False
  if mixed_evidence:
   report_id,originals=mixed_evidence
   official=call('GET','/api/admin/reports/'+report_id,token=token)['evidence']
   assert len(official)==len(originals)
   for item in official:
    binary('/api/reports/evidence/'+item['id'],token,404)
    assert binary(item['url'],token)==originals[item['id']]
  request=str(uuid.uuid4());payload={'state':'reviewed','reason':'Isolated review audit','expectedVersion':report['version']};proof=call('POST','/api/auth/step-up',{'action':'report.resolve','targetId':report['id'],'requestId':request,'otp':next_code(),'payload':payload},token);mutation=dict(payload,requestId=request,stepUpId=proof['authorizationId'])
  call('PATCH','/api/admin/reports/'+report['id'],dict(mutation,state='dismissed'),token,403)
  changed=call('PATCH','/api/admin/reports/'+report['id'],mutation,token);assert changed['state']=='reviewed' and changed['version']!='1';assert call('PATCH','/api/admin/reports/'+report['id'],mutation,token)==changed
  record=call('GET','/api/admin/report-operations/'+request,token=token);assert record['state']=='completed' and record['result']==changed;admin_checked=True
 report={'status':'passed','httpAssertions':checks,'canonicalJPEGOutputs':True,'avatarACL':True,'avatarOriginalResultSurvivesReplacement':True,'ownerOnlyAvatarHistoryAndDelete':True,'invalidImagePreservesOldAvatar':True,'chatMediaCannotBypassAvatarACL':True,'reportSourceAuthorization':True,'reportsDoNotCopyChatBodies':True,'mixedReportEvidenceOriginalBytesAndOwnerScope':mixed_evidence is not None,'adminStepUpGovernance':admin_checked,'scope':'avatar and selected report integration only; appeals, group avatars and full I remain unaccepted'}
 print(json.dumps(report))
finally:
 for token in tokens:
  try:call('POST','/api/auth/logout',{},token)
  except Exception:pass
