#!/usr/bin/env python3
"""Build the pure-Go CLI and its separately signed macOS Keychain helper."""
import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import platform
import plistlib
import re
import ssl
import subprocess
import sys
from urllib.parse import urlsplit


def run(arguments, directory=None, environment=None):
    result = subprocess.run(arguments, cwd=directory, env=environment, capture_output=True, text=True)
    if result.returncode:
        raise RuntimeError('Build or signature check failed: ' + (result.stderr or result.stdout)[-3000:])
    return result.stdout.strip()


def read_public_file(path):
    with Path(path).expanduser().open('rb') as source:
        data = source.read(65_537)
    if not data or len(data) > 65_536:
        raise RuntimeError('Deployment receipt or public CA exceeds its size limit or is empty')
    return data


def unique_json_object(pairs):
    value = dict(pairs)
    if len(pairs) != len(value):
        raise ValueError('Duplicate deployment receipt key')
    return value


def frontend_build_configuration():
    path = os.environ.get('JOBS_IM_FRONTEND_BUILD_RECEIPT')
    ca_path = os.environ.get('JOBS_IM_FRONTEND_PUBLIC_CA_FILE')
    if not path:
        if os.environ.get('JOBS_IM_ALLOW_UNCONFIGURED_BUILD') == '1' and not ca_path:
            return None, []
        raise RuntimeError('Deploy JobsIM first and set JOBS_IM_FRONTEND_BUILD_RECEIPT to its frontend-build.json')
    try:
        receipt = json.loads(read_public_file(path), object_pairs_hook=unique_json_object)
        if not isinstance(receipt, dict) or set(receipt) != {'mode', 'url', 'deploymentId'}:
            raise ValueError('Invalid receipt fields')
        mode, origin, deployment = (receipt[key] for key in ('mode', 'url', 'deploymentId'))
        if mode not in ('debug', 'online') or not isinstance(origin, str) or not isinstance(deployment, str):
            raise ValueError('Invalid receipt values')
        if not re.fullmatch(r'https://(?:\[[0-9a-fA-F:]+\]|[a-zA-Z0-9.-]+):[0-9]{1,5}', origin):
            raise ValueError('Invalid HTTPS origin')
        address = urlsplit(origin)
        if not address.hostname or not address.port or not re.fullmatch(
            r'[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}', deployment
        ):
            raise ValueError('Invalid deployment identity or port')
    except ValueError as error:
        raise RuntimeError('JOBS_IM_FRONTEND_BUILD_RECEIPT must contain mode, an HTTPS origin with an explicit port, and a deployment UUID') from error
    linker_flags = [f'-X main.builtMode={mode}', f'-X main.builtServer={origin}', f'-X main.builtDeployment={deployment}']
    if ca_path:
        if mode != 'debug':
            raise RuntimeError('An embedded public CA requires a debug deployment receipt')
        certificate = read_public_file(ca_path)
        if not re.fullmatch(rb'-----BEGIN CERTIFICATE-----\s+[A-Za-z0-9+/=\r\n]+-----END CERTIFICATE-----', certificate.strip()):
            raise RuntimeError('JOBS_IM_FRONTEND_PUBLIC_CA_FILE must contain one public PEM certificate')
        trust = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
        trust.load_verify_locations(cadata=certificate.decode('ascii'))
        if trust.cert_store_stats()['x509_ca'] != 1:
            raise RuntimeError('JOBS_IM_FRONTEND_PUBLIC_CA_FILE is not a CA certificate')
        linker_flags.append('-X main.builtPublicCA=' + base64.b64encode(certificate).decode('ascii'))
    return receipt, ['-ldflags', ' '.join(linker_flags)]


def jobs_package_source(official, mirror, sample, marker):
    """仅读取出口地区，测公共索引后再安装一次，保持原有版本锁和校验。"""
    import time

    def fetch(url, limit):
        try:
            response = subprocess.run(
                ["curl", "-q", "-fsSL", "--proto", "=https", "--proto-redir", "=https",
                 "--connect-timeout", "2", "--max-time", "4", "--max-filesize", str(limit), url],
                capture_output=True, timeout=6,
            )
        except (OSError, subprocess.TimeoutExpired):
            return b""
        if response.returncode in (130, -2):
            raise KeyboardInterrupt
        return response.stdout if not response.returncode else b""

    region = os.getenv("JOBS_DOWNLOAD_REGION", "").upper()
    if not region:
        trace = fetch("https://www.cloudflare.com/cdn-cgi/trace", 4096)
        codes = [row[4:] for row in trace.splitlines() if row.startswith(b"loc=")]
        region = codes[0].decode("ascii", "replace") if len(codes) == 1 else ""
    if region != "OVERSEAS" and (len(region) != 2 or not region.isascii() or not region.isalpha() or region in ("XX", "T1")):
        region = "unknown"
    best, fastest = "", 0
    for origin in ((mirror, official) if region == "CN" else (official,)):
        start = time.monotonic()
        payload = fetch(origin + sample, 1048576)
        elapsed = max(time.monotonic() - start, 0.001)
        if marker not in payload:
            continue
        speed = len(payload) / elapsed
        if speed > fastest:
            best, fastest = origin, speed
        if speed >= 32768 or (len(payload) < 16384 and elapsed < 1):
            break
    display_source = best or "未取得有效样本，沿用原配置"
    if (best.startswith(("https://", "http://")) and sys.stderr and sys.stderr.isatty()
            and "NO_COLOR" not in os.environ and os.getenv("TERM") not in (None, "", "dumb")
            and os.getenv("PLAIN_OUTPUT") != "1" and os.getenv("IS_SOURCETREE_RUNTIME") != "1"
            and not any(key.upper().startswith(("SOURCETREE", "SOURCE_TREE")) for key in os.environ)):
        display_source = f"\033[34;4m{best}\033[0m"
    print(f"下载出口 {region} · {display_source}", file=sys.stderr)
    return best


def jobs_go_source(go, project, environment):
    if "GOPROXY" in environment:
        return
    try:
        settings = run([go, "env", "-json", "GOENV", "GOPROXY"], project, dict(environment, GOTOOLCHAIN="local"))
        config = json.loads(settings)
        path = Path(config["GOENV"])
        if config["GOPROXY"] != "https://proxy.golang.org,direct":
            return
        if path.is_file() and re.search(rb"(?m)^GOPROXY=", path.read_bytes()):
            return
    except (OSError, RuntimeError, ValueError, KeyError):
        return
    official, mirror = "https://proxy.golang.org", "https://goproxy.cn"
    first = jobs_package_source(official, mirror, "/golang.org/x/text/@v/list", b"v0.")
    if first:
        # 正式下载只能回退到官方代理或上游，不能重新加入已排除的镜像。
        environment["GOPROXY"] = f"{mirror}|{official}|direct" if first == mirror else f"{official}|direct"


def build(args):
    project = Path(__file__).resolve().parents[2]
    output = args.output.expanduser().resolve()
    if output.exists() and any(output.iterdir()):
        raise RuntimeError('Use a new empty bundle directory; an existing successful package is never overwritten')
    deployment, linker_flags = frontend_build_configuration()
    output.mkdir(parents=True, exist_ok=True, mode=0o700)
    target = args.os or {'Darwin': 'darwin', 'Linux': 'linux', 'Windows': 'windows'}[platform.system()]
    architecture = args.arch or ('arm64' if platform.machine().lower() in ('arm64', 'aarch64') else 'amd64')
    binary = output / ('jobsim.exe' if target == 'windows' else 'jobsim')
    environment = dict(os.environ, CGO_ENABLED='0', GOMAXPROCS='2', GOOS=target, GOARCH=architecture)
    jobs_go_source(args.go, project, environment)
    run([args.go, 'build', '-p=1', '-mod=readonly', '-trimpath', '-buildvcs=false', *linker_flags,
         '-o', str(binary), './cmd/jobsim'], project, environment)
    assets = [binary]
    if target == 'darwin':
        if platform.system() != 'Darwin':
            raise RuntimeError('macOS packaging requires its native Swift and signing tools')
        if not args.local_adhoc and not args.sign_identity:
            raise RuntimeError('Explicit authorized signing identity or --local-adhoc required')
        helpers = output / 'Helpers'
        helpers.mkdir(mode=0o700, exist_ok=True)
        helper = helpers / 'JobsIMKeychain'
        swiftc = run(['/usr/bin/xcrun', '--find', 'swiftc'])
        sdk = run(['/usr/bin/xcrun', '--sdk', 'macosx', '--show-sdk-path'])
        apple_architecture = 'x86_64' if architecture == 'amd64' else 'arm64'
        run([swiftc, '-parse-as-library', '-O', '-j', '1', '-sdk', sdk, '-target', apple_architecture + '-apple-macosx13.0', '-framework', 'Foundation', '-framework', 'Security', str(project / '原生助手/Keychain/JobsIMKeychain.swift'), '-o', str(helper)])
        application = args.application_id
        if not application:
            raise RuntimeError('Explicit application identifier required; do not invent a signing Team ID')
        entitlements = helpers / 'Keychain.entitlements'
        entitlements.write_bytes(plistlib.dumps({'com.apple.application-identifier': application, 'keychain-access-groups': [application]}))
        os.chmod(entitlements, 0o600)
        run(['/usr/bin/codesign', '--force', '--sign', '-' if args.local_adhoc else args.sign_identity, '--identifier', application, '--entitlements', str(entitlements), str(helper)])
        run(['/usr/bin/codesign', '--verify', '--strict', str(helper)])
        os.chmod(helper, 0o700)
        (helpers / 'SHA256SUMS').write_text(hashlib.sha256(helper.read_bytes()).hexdigest() + '  JobsIMKeychain\n')
        os.chmod(helpers / 'SHA256SUMS', 0o600)
        assets += [helper, helpers / 'SHA256SUMS', entitlements]
    receipt = {'status': 'built', 'target': target + '/' + architecture, 'cgoEnabled': False, 'localAdhocOnly': bool(args.local_adhoc), 'nativeCredentialRuntimeVerified': False, 'assets': {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in assets}}
    if deployment is not None:
        receipt['frontendDeployment'] = deployment
    (output / 'BuildReceipt.json').write_text(json.dumps(receipt, indent=2) + '\n')
    print(json.dumps(receipt))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--go', default=os.environ.get('GO_BINARY', 'go'))
    parser.add_argument('--output', type=Path, required=True, help='Explicit bundle directory; existing user data is not touched')
    parser.add_argument('--os', choices=['darwin', 'linux', 'windows'])
    parser.add_argument('--arch', choices=['arm64', 'amd64'])
    parser.add_argument('--sign-identity', help='Existing authorized macOS signing identity; never a private key')
    parser.add_argument('--application-id', help='Actual entitled identifier, or explicit independent local diagnostic identifier')
    parser.add_argument('--local-adhoc', action='store_true', help='Local diagnostic signature only; not a distributable signing assertion')
    args = parser.parse_args()
    try:
        build(args)
    except (OSError, RuntimeError) as error:
        print(str(error), file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
