#!/usr/bin/env python3
"""Exercise database reset only on a new private JobsIM fixture."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import runpy
import socket
import ssl
import subprocess
import tempfile
import time
import urllib.error
import urllib.request
import uuid

repo = Path(__file__).resolve().parents[3]
entry = repo / '部署/MacOS/【MacOS】数据库数据归零.command'
pty_helpers = runpy.run_path(str(Path(__file__).parent / '成对原生集成.py/成对原生集成.py'))
roles = ('identity', 'directory', 'conversation', 'message', 'media', 'control', 'sync')

parser = argparse.ArgumentParser(description=__doc__)
for name in ('pg-bin', 'jobsimd', 'nats-server', 'openssl'):
    parser.add_argument('--' + name, type=Path, required=True)
args = parser.parse_args()
pg = args.pg_bin.resolve()


def run(tool, *args, env=None, check=True):
    p = subprocess.run([str(pg / tool), *map(str,args)], capture_output=True, text=True, env=env, timeout=35)
    if check and p.returncode:
        raise RuntimeError(p.stderr)
    return p

def run_reset(environment, backup, log):
    child, master = pty_helpers['start_pty']([str(entry)], environment)
    try:
        result = pty_helpers['wait_pty'](child, master, log, [
            ('归零方式', b'\r'),
            ('← 返回上一层', b'\x1b[B\r'),
            ('请输入或拖入绝对目录', (str(backup)+'\r').encode()),
        ], timeout=45)
    finally:
        os.close(master)
    output = log.read_text(errors='replace')
    if result['exitCode'] != 0:
        raise RuntimeError(output)
    return output


def wait_ready(process, check):
    deadline = time.monotonic()+16
    while time.monotonic()<deadline:
        if process.poll() is not None:
            raise RuntimeError(f'service stopped with {process.returncode}')
        try:
            if check():
                return
        except OSError:
            pass
        time.sleep(.1)
    raise RuntimeError('service never became ready')

def safe_ports():
    listening = []
    try:
        for _ in range(4):
            listener = socket.socket()
            listener.bind(('127.0.0.1',0))
            listening.append(listener)
        for base in range(42000, 54000, 13):
            ports_to_bind = []
            try:
                for port in range(base,base+9):
                    listener = socket.socket()
                    listener.bind(('127.0.0.1',port))
                    ports_to_bind.append(listener)
            except OSError:
                listener.close()
                continue
            else:
                return [*map(lambda s:s.getsockname()[1],listening),base]
            finally:
                for listener in ports_to_bind:
                    listener.close()
    finally:
        for listener in listening:
            listener.close()

with tempfile.TemporaryDirectory(prefix='jobsim-reset-real-') as workspace:
    root = Path(workspace).resolve()
    os.umask(0o077)
    state = root/'instance'
    app_state = state/'Application'
    backup = root/'归零 备份'
    for folder in [app_state,backup,*[state/d for d in ('Secrets','TLS','Logs','Processes')]]:
        folder.mkdir(parents=True,mode=0o700, exist_ok=True)
    password = 'isolated-synthetic-only'
    (state/'Secrets/operator.password').write_text(password+'\n')
    token_file=state/'Secrets/nats.token'
    token_file.write_text('isolated-synthetic-nats-only\n')
    token_file.chmod(0o600)
    (state/'owner').write_text(f'{repo}\n{os.getuid()}\n')
    main_port,journal_port,https_port,nats_port,role_base=safe_ports()
    url=f'https://127.0.0.1:{https_port}'
    (state/'receipt.txt').write_text(f'project={repo}\nuid={os.getuid()}\npg_main={main_port}\npg_journal={journal_port}\nhttps={https_port}\nrole_base={role_base}\n')
    env = {k:v for k,v in os.environ.items() if not k.startswith(('JOBS_IM_', 'PG'))}
    env.update(JOBS_IM_PG_BIN=str(pg),JOBS_IM_DEPLOY_STATE=str(state),JOBS_IM_RECOVERY_DIR=str(root/'RecoveryKeys'),
        JOBS_IM_PG_PORT=str(main_port),JOBS_IM_JOURNAL_PORT=str(journal_port),JOBS_IM_HTTPS_PORT=str(https_port),
        JOBS_IM_INTERNAL_PORT=str(role_base),JOBS_IM_NATS_PORT=str(nats_port),JOBS_IM_OPENSSL=str(args.openssl.resolve()),
        JOBS_IM_NATS_URL=f'nats://127.0.0.1:{nats_port}',JOBS_IM_NATS_TOKEN_FILE=str(token_file),PGPASSWORD=password, LC_ALL='C.UTF-8')
    reset_env = env.copy()
    reset_env['TERM'] = 'xterm-256color'
    for role in (*roles,'journal','governance'):
        dbrole='identity' if role=='governance' else role
        port = journal_port if role=='journal' else main_port
        env['JOBS_IM_'+role.upper()+'_DATABASE_URL']=f'postgresql://jobsim_{dbrole}:{password}@127.0.0.1:{port}/jobsim_{dbrole}?sslmode=disable'
    env['JOBS_IM_DATABASE_URL']=env['JOBS_IM_IDENTITY_DATABASE_URL']
    env['JOBS_IM_PUBLIC_URL']=url
    openssl = str(args.openssl.resolve())
    cert,key=state/'TLS/ca.crt',state/'TLS/server.key'
    subprocess.run([openssl,'req','-x509','-newkey','rsa:2048','-nodes','-days','1','-keyout',str(key),'-out',str(cert),'-subj','/CN=isolated-jobsim-test','-addext','subjectAltName=IP:127.0.0.1'],
        check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
    nats_bin = args.nats_server.resolve()
    nats_config=state/'Secrets/nats.conf'
    nats_config.write_text(f'host: "127.0.0.1"\nport: {nats_port}\nauthorization {{ token: "isolated-synthetic-nats-only" }}\njetstream {{ store_dir: "{app_state/"JetStream"}" }}\n')
    server=nats=None
    ssl_context=ssl.create_default_context(cafile=str(cert))
    def stop_child(process):
        if process is None or process.poll() is not None:
            return
        process.terminate()
        process.wait(timeout=10)
    def http(path,body=None,token=None):
        headers = {'Content-Type':'application/json'}
        if token:
            headers['Authorization']='Bearer '+token
        request=urllib.request.Request(url+path, data=json.dumps(body).encode() if body is not None else None, headers=headers)
        try:
            with urllib.request.urlopen(request,context=ssl_context,timeout=3) as reply:
                return reply.status,json.load(reply)
        except urllib.error.HTTPError as e:
            return e.code,json.load(e)
    def start_application(log):
        global server, nats
        nats=subprocess.Popen([str(nats_bin),'-c',str(nats_config)], stdout=log,stderr=log)
        (state/'Processes/nats.pid').write_text(str(nats.pid)+'\n')
        (state/'Processes/nats.config.sha256').write_text(hashlib.sha256(nats_config.read_bytes()).hexdigest()+'\n')
        def nats_ready():
            with socket.create_connection(('127.0.0.1',nats_port),timeout=.5):
                return True
        wait_ready(nats,nats_ready)
        server=subprocess.Popen([str(args.jobsimd.resolve()),'--addr',f'127.0.0.1:{https_port}','--internal-base-port',str(role_base),
             '--state-dir',str(app_state),'--tls-cert',str(cert),'--tls-key',str(key),'--local-test-registration'], env=env,stdout=log,stderr=log)
        wait_ready(server,lambda:http('/api/health')[0]==200)
    def start(name, port):
        run('pg_ctl','-D',state/(name+'Database'),'-l',state/'Logs'/('pg-'+name+'.log'),'-w','-t','10','-o',f"-p {port} -h 127.0.0.1 -k ''",'start')
    def stop(name):
        run('pg_ctl','-D',state/(name+'Database'),'-w','-m','fast','-t','10','stop',check=False)
    def sql(port,database,statement):
        return run('psql','-X','-q','-U','jobsim_operator','-h','127.0.0.1','-p',port,'-d',database,
            '-A','-t','-v','ON_ERROR_STOP=1','-c',statement,env=env).stdout.strip()
    try:
        for name,port in [('Main',main_port),('Journal',journal_port)]:
            path=state/(name+'Database')
            run('initdb','-D',path,'-U','jobsim_operator','--auth-host=scram-sha-256','--encoding=UTF8','--locale=C','--pwfile',state/'Secrets/operator.password')
            cluster=run('pg_controldata',path).stdout
            identifier=next(line.split(':',1)[1].strip() for line in cluster.splitlines() if line.startswith('Database system identifier:'))
            (state/'Processes'/(name+'.cluster')).write_text(identifier+'\n')
            start(name,port)
        for role in (*roles,'journal'):
            port=journal_port if role=='journal' else main_port
            role_name='jobsim_'+role
            sql(port,'postgres',f"CREATE ROLE {role_name} LOGIN PASSWORD '{password}'")
            sql(port,'postgres',f'CREATE DATABASE {role_name} OWNER {role_name}')
            sql(port,role_name,f'GRANT EXECUTE ON FUNCTION pg_control_system() TO {role_name}')
        log_path=root/'services.log'
        with log_path.open('wb') as log:
            try:
                start_application(log)
                deployment=json.loads((app_state/'instance.json').read_text())['deploymentId']
                (state/'frontend-build.json').write_text(json.dumps({'mode':'debug','deploymentId':deployment}))
                for account in ('fixture_one','fixture_two'):
                    status,reply=http('/api/auth/register',{'username':account,'password':'test-fixture-good-password','deviceName':'fixture','requestId':str(uuid.uuid4())})
                    assert status in (200,201),(status,reply.get('error'))
                auth_count=sql(main_port,'jobsim_identity','SELECT count(*) FROM auth.users')
                assert auth_count=='2',auth_count
                sender=sql(main_port,'jobsim_identity',"SELECT id FROM auth.users WHERE username='fixture_one'")
                conversation=str(uuid.uuid4())
                message=str(uuid.uuid4())
                deletion=str(uuid.uuid4())
                floor_user=str(uuid.uuid4())
                sql(main_port,'jobsim_conversation',f"INSERT INTO conversation.conversations(id,kind,title,owner_id) VALUES('{conversation}','self','Fixture','{sender}'); INSERT INTO conversation.members(conversation_id,user_id,role) VALUES('{conversation}','{sender}','owner')")
                sql(main_port,'jobsim_message',f"""INSERT INTO message.messages(id,conversation_id,sender_id,client_msg_id,payload_digest,type,text,sequence) VALUES('{message}','{conversation}','{sender}','fixture-message',decode(repeat('00',32),'hex'),'text','synthetic-message',1);
                     INSERT INTO message.events(conversation_id,sequence,message_id) VALUES('{conversation}',1,'{message}');
                     INSERT INTO message.account_erasure_floors(user_id,deletion_id,request_version) VALUES('{floor_user}','{deletion}',7);""")
                for _ in range(30):
                    cursor=sql(main_port,'jobsim_sync',"SELECT count(*) FROM sync.origins WHERE owner='message'")
                    if int(cursor)>0: break
                    time.sleep(.2)
                assert int(cursor)>0,'fixture JetStream did not ingest a message reference'
                stop_child(server);stop_child(nats)
                marker=app_state/'test-attachment'
                marker.write_text('synthetic attachment preserved on disk')
                clock=sql(main_port,'jobsim_message','SELECT revision FROM message.sync_clock')
                epoch=sql(journal_port,'jobsim_journal','SELECT restore_epoch FROM journal.restore_epochs')
                assert int(clock)>0 and (app_state/'JetStream').is_dir()
                stop('Main');stop('Journal')
                completed = run_reset(reset_env, backup, root / 'reset.log')
                archive = next(backup.glob('*/JobsIM-*.cms'))
                assert hashlib.sha256(archive.read_bytes()).hexdigest() == archive.with_suffix('.cms.sha256').read_text().split()[0]
                assert '已生成并解密验真' in completed and '旧 JetStream 已隔离保留' in completed
                assert not list((app_state/'JetStream').iterdir()) and list(app_state.glob('RetiredJetStream-*/JetStream'))
                assert marker.exists() and not (app_state/'database-reset.pending').exists()
                start('Main',main_port); start('Journal',journal_port)
                start_application(log)
                time.sleep(2)
                assert sql(main_port,'jobsim_identity','SELECT count(*) FROM auth.users')=='0'
                assert sql(main_port,'jobsim_conversation','SELECT count(*) FROM conversation.members')=='0'
                assert sql(main_port,'jobsim_message','SELECT count(*) FROM message.messages')=='0'
                assert sql(main_port,'jobsim_message','SELECT count(*) FROM message.events')=='0'
                assert sql(main_port,'jobsim_sync','SELECT count(*) FROM sync.origins')=='0'
                assert sql(main_port,'jobsim_identity','SELECT deployment_id FROM governance.instance')==deployment
                assert sql(main_port,'jobsim_message','SELECT revision FROM message.sync_clock')==clock
                assert sql(main_port,'jobsim_message',f"SELECT request_version FROM message.account_erasure_floors WHERE user_id='{floor_user}'")=='7'
                assert sql(journal_port,'jobsim_journal','SELECT restore_epoch FROM journal.restore_epochs')==epoch
                assert http('/api/auth/login',{'username':'fixture_one','password':'test-fixture-good-password','deviceName':'fixture','requestId':str(uuid.uuid4())})[0]==401
                assert http('/api/auth/register',{'username':'fixture_one','password':'test-fixture-good-password','deviceName':'fixture','requestId':str(uuid.uuid4())})[0] in (200,201)
            except BaseException:
                print(log_path.read_text()[-9000:])
                raise
            finally:
                stop_child(server); stop_child(nats)
        print('PASS actual current Go migrations in all nine roles; dual PG18, NATS and TLS restart; real auth registration, relation and message FK clearing; new empty broker; preserved governance identity, clock, erasure floor, journal epoch and attachment file; old login denied and registration allowed')
    finally:
        stop('Main');stop('Journal')
