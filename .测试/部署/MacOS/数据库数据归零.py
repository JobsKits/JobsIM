#!/usr/bin/env python3
"""Exercise database reset and optional PostgreSQL upgrade on a private JobsIM fixture."""

import argparse
import fcntl
import hashlib
import json
import os
from pathlib import Path
import runpy
import secrets
import socket
import sqlite3
import ssl
import subprocess
import tempfile
import time
import urllib.error
import urllib.request
import uuid

repo = Path(__file__).resolve().parents[3]
entry = repo / '部署/MacOS/【MacOS】数据库数据归零.command'
deploy = repo / '部署/MacOS/【MacOS】部署.command/【MacOS】部署.command'
undeploy = repo / '部署/MacOS/【MacOS】反部署.command/【MacOS】反部署.command'
pty_helpers = runpy.run_path(str(Path(__file__).parent / '成对原生集成.py/成对原生集成.py'))
roles = ('identity', 'directory', 'conversation', 'message', 'media', 'control', 'sync')

parser = argparse.ArgumentParser(description=__doc__)
for name in ('pg-bin', 'jobsimd', 'nats-server', 'openssl'):
    parser.add_argument('--' + name, type=Path, required=True)
parser.add_argument('--without-backup', action='store_true', help='Use the separate uppercase YES confirmation.')
parser.add_argument('--go', type=Path, help='Also test CLI SQLite cleanup with an installed Go toolchain and cached modules.')
parser.add_argument('--upgrade-to-pg-bin', type=Path, help='Upgrade both fixture clusters from 18 to 19 before reset.')
args = parser.parse_args()
pg = args.pg_bin.resolve()


def run(tool, *args, env=None, check=True):
    p = subprocess.run([str(pg / tool), *map(str,args)], capture_output=True, text=True, env=env, timeout=35)
    if check and p.returncode:
        raise RuntimeError(p.stderr)
    return p

# 从正式菜单执行取消、备份后归零或直接归零。
def run_reset(environment, backup, log, *, cancel=False, busy=False):
    if cancel:
        actions = [('归零方式', b'\x1b')]
    elif args.without_backup:
        actions = [('归零方式', b'\x1b[B\r'), ('进行二次确认。', b'YES\r')]
    else:
        actions = [
            ('归零方式', b'\r'),
            ('← 返回上一层', b'\x1b[B\r'),
            ('请输入或拖入绝对目录', (str(backup)+'\r').encode()),
        ]
    child, master = pty_helpers['start_pty']([str(entry)], environment)
    try:
        result = pty_helpers['wait_pty'](child, master, log, actions, timeout=45)
    finally:
        os.close(master)
    output = log.read_text(errors='replace')
    if busy:
        assert result['exitCode'] != 0 and '预检本机 CLI SQLite｜失败' in output, output
        assert '清理 1/7' not in output and '业务数据库归零完成' not in output
    elif result['exitCode'] != 0:
        raise RuntimeError(output)
    return output


# 模拟旧版首次登录失败，仅有认证库且没有用户 ID 或会话库。
def seed_pending_login(home, deployment, url, cert):
    trust = hashlib.sha256(cert.read_bytes()).hexdigest()
    profile = hashlib.sha256(f'{url}:{trust}:{deployment}'.encode()).hexdigest()
    username = 'fixture_one'
    directory = home / 'Library/Application Support/JobsIM/CLI/Authentication' / profile / hashlib.sha256(username.encode()).hexdigest()
    directory.mkdir(parents=True, mode=0o700)
    database = directory / 'authentication.sqlite'
    payload = {'status': 'initial_pending', 'pending': [{'mode': 'login', 'username': username, 'requestId': str(uuid.uuid4())}]}
    connection = sqlite3.connect(database)
    try:
        connection.execute('PRAGMA journal_mode=WAL')
        connection.execute('CREATE TABLE authentication_state(singleton INTEGER PRIMARY KEY CHECK(singleton=1),payload TEXT NOT NULL)')
        connection.execute('INSERT INTO authentication_state VALUES(1,?)', (json.dumps(payload),))
        connection.commit()
    finally:
        connection.close()
    database.chmod(0o600)
    return database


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

def upgrade_fixture(state, environment):
    origin = state/'.Deployment'
    origin.mkdir(mode=0o700)
    device = subprocess.check_output(['/bin/df', '-P', str(state)], text=True).splitlines()[1].split()[0]
    volume_info = subprocess.check_output(['/usr/sbin/diskutil', 'info', '-plist', device])
    volume = subprocess.check_output(['/usr/bin/plutil', '-extract', 'VolumeUUID', 'raw', '-o', '-', '-'], input=volume_info).decode().strip().upper()
    (origin/'origin').write_text(f'JobsIM-resources-v2\n{os.getuid()}\n{state}\n{volume}:{state.stat().st_ino}\n1\n')
    (origin/'resources.tsv').write_text(''.join(
        f'reused\t{entry.name}\t{"d" if entry.is_dir() else "f"}\t{volume}:{entry.stat().st_ino}\n'
        for entry in state.iterdir() if entry != origin
    ))
    migration_env = dict(environment, JOBS_IM_PG_OLD_BIN=str(pg), JOBS_IM_PG_NEW_BIN=str(args.upgrade_to_pg_bin.resolve()))
    command = [str(deploy), 'upgrade-postgresql', '--state', str(state), '--yes']
    old_clusters = {name:(state/'Processes'/f'{name}.cluster').read_text() for name in ('Main','Journal')}
    migration = subprocess.run(command, env=migration_env, capture_output=True, text=True, timeout=100)
    if migration.returncode:
        for log in (*origin.glob('postgresql-19.*/*/migration.log'), *origin.glob('postgresql-19.*/*/new/pg_upgrade_output.d/*/log/pg_upgrade_server.log')):
            print(log.read_text(errors='replace')[-4000:])
        raise RuntimeError(migration.stdout + migration.stderr)
    retained = next(path.parent for path in origin.glob('postgresql-19.*/completed'))
    for name, old_identity in old_clusters.items():
        assert (state/(name+'Database')/'PG_VERSION').read_text().strip() == '19'
        assert (retained/name/'old'/'PG_VERSION').read_text().strip() == '18'
        assert old_identity == (retained/name/'receipt').read_text().split()[1]+'\n'
        assert (state/'Processes'/f'{name}.cluster').read_text() != old_identity
    assert not (origin/'postgresql-19.pending').exists()
    assert not (state/'Lock').exists()
    # Re-create the checkpoint shape after Main publication and before Journal publication.
    journal = state/'JournalDatabase'
    journal.rename(retained/'Journal/new')
    (retained/'Journal/old').rename(journal)
    (state/'Processes/Journal.cluster').write_text(old_clusters['Journal'])
    (retained/'completed').rename(origin/'postgresql-19.pending')
    blocked = subprocess.run([str(deploy), 'run', '--state', str(state), '--yes'], env=migration_env, capture_output=True, text=True, timeout=15)
    assert blocked.returncode == 2 and '双库切换尚未完成' in blocked.stderr
    recovery = subprocess.run([str(undeploy), *command[1:]], env=migration_env, check=True, capture_output=True, text=True, timeout=30)
    assert '已切换业务库和独立日志库' in recovery.stdout
    assert (retained/'Journal/old'/'PG_VERSION').read_text().strip() == '18'
    assert not (origin/'postgresql-19.pending').exists() and not (state/'Lock').exists()
    repeat = subprocess.run(command, env=migration_env, check=True, capture_output=True, text=True, timeout=15)
    assert '已经是 PostgreSQL 19' in repeat.stdout

with tempfile.TemporaryDirectory(prefix='jobsim-reset-real-') as workspace:
    root = Path(workspace).resolve()
    sql_asset = root / 'reset.sql'
    marker = '    cat > "$JOBSIM_ASSETS/数据库数据归零/reset.sql"'
    sql_asset.write_text(deploy.read_text().split(marker,1)[1].split('\n',1)[1].split('\nJOBS_IM_FILE\n',1)[0]+'\n')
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
    home = root / '隔离 用户'
    home.mkdir(mode=0o700)
    reset_env.update(HOME=str(home), XDG_CONFIG_HOME=str(home / '.config'), TERM='xterm-256color')
    if args.go:
        go = args.go.resolve(strict=True)
        cache = subprocess.check_output([go, 'env', '-json', 'GOMODCACHE', 'GOCACHE'],
                                        env={**env, 'GOTOOLCHAIN': 'local', 'GOWORK': 'off'}, text=True)
        reset_env.update(JOBS_IM_GO=str(go), GOPROXY='off', **json.loads(cache))
    for role in (*roles,'journal','governance'):
        dbrole='identity' if role=='governance' else role
        port = journal_port if role=='journal' else main_port
        env['JOBS_IM_'+role.upper()+'_DATABASE_URL']=f'postgresql://jobsim_{dbrole}:{password}@127.0.0.1:{port}/jobsim_{dbrole}?sslmode=disable'
    env['JOBS_IM_DATABASE_URL']=env['JOBS_IM_IDENTITY_DATABASE_URL']
    env['JOBS_IM_PUBLIC_URL']=url
    reset_code = secrets.token_hex(32)
    code_file = state / 'Secrets' / 'debug-reset.code'
    code_file.write_text(reset_code + '\n')
    env['JOBS_IM_DEBUG_DATA_RESET_CODE_FILE'] = str(code_file)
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
    def http(path,body=None,token=None,method=None):
        headers = {'Content-Type':'application/json'}
        if token:
            headers['Authorization']='Bearer '+token
        request=urllib.request.Request(url+path, data=json.dumps(body).encode() if body is not None else None, headers=headers, method=method)
        try:
            with urllib.request.urlopen(request,context=ssl_context,timeout=30 if path == '/api/debug/data-reset' else 3) as reply:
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

    def check_reset_clocks():
        for owner in ('auth', 'directory', 'conversation', 'message', 'sync'):
            role = 'identity' if owner == 'auth' else owner
            aligned = sql(main_port, 'jobsim_' + role, f"""
                SELECT c.reset_revision = c.revision AND p.revision = c.revision
                    AND NOT EXISTS (SELECT 1 FROM {owner}.sync_outbox)
                FROM {owner}.sync_clock c CROSS JOIN {owner}.sync_publication p
                WHERE c.singleton AND p.singleton""")
            assert aligned == 't', f'{owner} reset boundary or publication missing'

    def register_and_sync():
        status, account = http('/api/auth/register', {'username':'fixture_one','password':'test-fixture-good-password',
            'deviceName':'fixture','requestId':str(uuid.uuid4())})
        assert status in (200, 201), (status, account.get('error'))
        token = account['token']
        store = {'schemaVersion':'2', 'storeGeneration':str(uuid.uuid4())}
        status, reply = http('/api/sync/device', dict(store, requestId=str(uuid.uuid4())), token, 'PUT')
        assert status == 200, (status, reply.get('error'))
        status, reply = http('/api/sync/snapshots', dict(store, requestId=str(uuid.uuid4()), pageSize=17), token)
        assert status == 201, (status, reply.get('error'))
        assert sql(main_port, 'jobsim_sync', "SELECT revision FROM sync.owner_import WHERE owner='message'") == clock
        # 旧前缀之后的新注册事件必须能继续通过 HTTPS 导入和 JetStream 发布。
        revision = sql(main_port, 'jobsim_identity', 'SELECT revision FROM auth.sync_clock WHERE revision > reset_revision')
        assert revision and sql(main_port, 'jobsim_sync', "SELECT revision FROM sync.owner_import WHERE owner='auth'") == revision
        for _ in range(30):
            if sql(main_port, 'jobsim_identity', 'SELECT revision FROM auth.sync_publication') == revision:
                break
            time.sleep(0.2)
        else:
            raise AssertionError('JetStream publication stalled after database reset')
        return token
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
                if args.upgrade_to_pg_bin:
                    stop('Main');stop('Journal')
                    upgrade_fixture(state, reset_env)
                    pg = args.upgrade_to_pg_bin.resolve()
                    reset_env['JOBS_IM_PG_BIN'] = str(pg)
                    start('Main',main_port); start('Journal',journal_port)
                    start_application(log)
                    assert sql(main_port,'postgres','SHOW server_version_num').startswith('19')
                    assert sql(journal_port,'postgres','SHOW server_version_num').startswith('19')
                    assert sql(main_port,'jobsim_identity','SELECT count(*) FROM auth.users')==auth_count
                    assert sql(main_port,'jobsim_message',f"SELECT text FROM message.messages WHERE id='{message}'")=='synthetic-message'
                    assert sql(journal_port,'jobsim_journal','SELECT restore_epoch FROM journal.restore_epochs')==epoch
                    assert http('/api/auth/login',{'username':'fixture_one','password':'test-fixture-good-password','deviceName':'fixture','requestId':str(uuid.uuid4())})[0]==200
                    stop_child(server); stop_child(nats)
                    print('PASS PostgreSQL 18 to 19: both populations reopen, account login and message survive, original clusters retained')
                # 模拟旧版归零造成的发布行丢失及尚未追平的导入游标。预检不得提前迁移。
                sql(main_port, 'jobsim_message', 'ALTER TABLE message.sync_clock DROP COLUMN reset_revision; DELETE FROM message.sync_publication')
                sql(main_port, 'jobsim_sync', "INSERT INTO sync.owner_import(owner,revision) VALUES('message',0) ON CONFLICT(owner) DO UPDATE SET revision=0")
                run('psql', '-X', '-q', '-U', 'jobsim_operator', '-h', '127.0.0.1', '-p', main_port, '-d', 'jobsim_message',
                    '-v', 'reset_role=message', '-v', 'reset_deployment=' + deployment, '-v', 'reset_data_dir=' + str(state/'MainDatabase'),
                    '-v', 'reset_windows=0', '-v', 'reset_apply=0', '-f', sql_asset, env=env)
                assert sql(main_port, 'jobsim_message', "SELECT count(*) FROM pg_attribute WHERE attrelid='message.sync_clock'::regclass AND attname='reset_revision'") == '0'
                assert sql(main_port, 'jobsim_message', 'SELECT count(*) FROM message.messages') == '1'
                stop('Main');stop('Journal')
                if args.go:
                    (state / 'connection.json').write_text(json.dumps({'deploymentId': deployment, 'url': url}))
                    target = seed_pending_login(home, deployment, url, cert)
                    other = seed_pending_login(home, str(uuid.uuid4()), url, cert)
                    before, protected = target.read_bytes(), other.read_bytes()
                    cancelled = run_reset(reset_env, backup, root / 'cancel.log', cancel=True)
                    assert '已取消，未执行归零' in cancelled
                    assert target.read_bytes() == before and other.read_bytes() == protected
                    with (target.parent / '.auth.lock').open('xb') as lock:
                        fcntl.flock(lock.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
                        run_reset(reset_env, backup, root / 'busy.log', busy=True)
                    assert target.read_bytes() == before and other.read_bytes() == protected
                    assert not (app_state / 'database-reset.pending').exists()
                completed = run_reset(reset_env, backup, root / 'reset.log')
                if args.go:
                    assert '预检本机 CLI SQLite' in completed and '清理本机 CLI SQLite' in completed
                    assert not target.exists() and other.read_bytes() == protected
                    print('PASS CLI SQLite: cancel and active CLI retained both, retry removed only the matched legacy pending login')
                if args.without_backup:
                    assert not list(backup.iterdir()) and '已生成并解密验真' not in completed
                else:
                    archive = next(backup.glob('*/JobsIM-*.cms'))
                    assert hashlib.sha256(archive.read_bytes()).hexdigest() == archive.with_suffix('.cms.sha256').read_text().split()[0]
                    assert '已生成并解密验真' in completed
                assert '旧 JetStream 已隔离保留' in completed
                assert '预检 1/7 · identity' in completed
                assert '清理 7/7 · sync' in completed
                assert '隔离旧 JetStream｜完成' in completed
                assert not list((app_state/'JetStream').iterdir()) and list(app_state.glob('RetiredJetStream-*/JetStream'))
                assert marker.exists() and not (app_state/'database-reset.pending').exists()
                start('Main',main_port); start('Journal',journal_port)
                check_reset_clocks()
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
                token = register_and_sync()
                sql(main_port, 'jobsim_sync', "UPDATE sync.owner_import SET revision=0 WHERE owner='auth'")
                status, result = http('/api/debug/data-reset', {'requestId': str(uuid.uuid4()), 'confirmation': 'YES',
                    'authorizationCode': reset_code}, token)
                assert status == 200 and result['reset'], (status, result.get('error'))
                check_reset_clocks()
                register_and_sync()
                print('PASS offline and debug reset: owner clocks, empty outboxes, publication, device registration and fresh snapshot')
            except BaseException:
                print(log_path.read_text()[-9000:])
                raise
            finally:
                stop_child(server); stop_child(nats)
        version = run('pg_ctl', '--version').stdout.strip().removeprefix('pg_ctl ')
        print(f'PASS actual current Go migrations in all nine roles; dual {version}, NATS and TLS restart; real auth registration, relation and message FK clearing; new empty broker; preserved governance identity, clock, erasure floor, journal epoch and attachment file; old login denied and registration allowed')
    finally:
        stop('Main');stop('Journal')
