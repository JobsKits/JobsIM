// 以同一套读取方法覆盖完整仓库和仅保留一个系统的副本。
import fs from 'node:fs';
import path from 'node:path';
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import os from 'node:os';

const systems = ['MacOS','Windows','Ubuntu','Debian','AlibabaCloudLinux','RockyLinux'];
function scriptName(system, action) {
  const ext = system === 'Windows' ? 'ps1' : system === 'MacOS' ? 'command' : 'sh';
  return '【' + system + '】' + action + '.' + ext;
}
function present(root) {
  return systems.filter(os => fs.existsSync(path.join(root,'部署',os)));
}

function extractWindows(file, target) {
  const command = String.raw`
    $ErrorActionPreference='Stop'
    $tokens=$null; $errors=$null
    $ast=[Management.Automation.Language.Parser]::ParseFile($env:FILE,[ref]$tokens,[ref]$errors)
    if ($errors) { throw "$errors" }
    $fn=$ast.Find({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Write-EmbeddedAssets'},$false)
    . ([ScriptBlock]::Create($fn.Extent.Text))
    Write-EmbeddedAssets $env:OUTPUT
  `;
  execFileSync('pwsh', ['-NoLogo','-NoProfile','-Command',command], {
    cwd:os.tmpdir(),env:{...process.env,FILE:file,OUTPUT:target},timeout:20000
  });
}

export function extractAssets(root, target) {
  const system=present(root)[0];
  assert(system, '至少保留一个系统部署目录');
  const name=scriptName(system,'部署');
  const file=path.join(root,'部署',system,name,name);
  if (system==='Windows') {
    extractWindows(file,target);
    return;
  }
  const source=fs.readFileSync(file,'utf8').replaceAll('\r\n','\n');
  const pattern = /^    (cat|base64 -[Dd]) > "\$JOBSIM_ASSETS\/([^"]+)" <<'JOBS_IM_FILE' \|\| return 2\n([\s\S]*?)\nJOBS_IM_FILE$/gm;
  for (const [, command, resource, body] of source.matchAll(pattern)) {
    const destination = path.resolve(target, resource);
    assert(destination.startsWith(path.resolve(target) + path.sep));
    fs.mkdirSync(path.dirname(destination), {recursive:true});
    fs.writeFileSync(destination, command === 'cat' ? body + '\n' : Buffer.from(body, 'base64'));
  }
  assert(fs.existsSync(path.join(target, 'deploy-tools.lock.tsv')));
}

// 每次只带一个系统。仅提取生产函数，不启动服务，不读写用户实例。
if (process.argv[1] && fs.realpathSync(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const root = fileURLToPath(new URL('../../', import.meta.url));
  const work = fs.mkdtempSync(path.join(fs.realpathSync(os.tmpdir()), 'JobsIM 单系统 (隔离) '));
  try {
    const expected = path.join(work, '对照');
    extractAssets(root, expected);
    const platforms = present(root);
    assert.deepEqual(fs.readdirSync(path.join(root, '部署')).filter(x => !x.startsWith('.') && x !== 'README.md').sort(), [...platforms].sort());
    for (const platform of platforms) {
      const target = path.join(work, '部署', platform);
      fs.cpSync(path.join(root, '部署', platform), target, {recursive:true});
      try {
        for (const action of ['部署','反部署']) {
          const ext = platform === 'Windows' ? 'ps1' : platform === 'MacOS' ? 'command' : 'sh';
          const name = '【' + platform + '】' + action + '.' + ext;
          const file = path.join(target, name, name);
          const output = path.join(work, '本轮');
          const code = fs.readFileSync(file, 'utf8');
          assert(!/部署[\\/]公共组件|部署[\\/]deploy-tools\.lock\.tsv/.test(code));

          assert.doesNotMatch(code, /--height(?:=|\s)/, name + ' 菜单必须使用备用屏');
          const menus = code.split('\n').filter(line => line.includes('--no-height') && !line.includes('--filter='));
          assert.equal(menus.length, platform === 'Windows' ? 1 : platform === 'MacOS' ? 3 : 4, name + ' 菜单覆盖');
          for (const menu of menus) assert(menu.includes('--layout=reverse'), name + ' 菜单应从顶部排列');
          for (const key of ['FZF_DEFAULT_OPTS','FZF_DEFAULT_OPTS_FILE','FZF_DEFAULT_COMMAND']) {
            assert(code.includes(key), name + ' 缺少默认配置隔离 ' + key);
          }
          const env = {...process.env, FILE:file, OUTPUT:output, TMPDIR:work, PLAIN_OUTPUT:'1'};
          const options={cwd:work,env,timeout:20000};
          if (platform === 'Windows') {
            extractWindows(file,output);
          } else {
            const shell=platform === 'MacOS' ? 'zsh' : 'bash';
            execFileSync(shell, ['-n', file], options);
            const probe=path.join(work,'probe.'+ext);
            const body=code.replace(/\nmain "\$@"\s*$/, '\n');
            assert.notEqual(body,code);
            fs.writeFileSync(probe,body+String.raw`
              set -eu
              trap - EXIT
              jobsim_prepare_assets
              cp -R "$JOBSIM_ASSETS" "$OUTPUT"
              original="$JOBSIM_ASSETS"
              jobsim_clear_assets
              [[ ! -e "$original" ]]
            `);
            execFileSync(shell,[probe],options);
          }
          for (const f of fs.readdirSync(expected,{recursive:true})) {
            if (fs.statSync(path.join(expected,f)).isFile()) {
              assert(fs.readFileSync(path.join(expected,f)).equals(fs.readFileSync(path.join(output,f))), name+' '+f);
            }
          }
          fs.rmSync(output,{recursive:true});
          console.log('PASS',name);
        }
      } finally {
        fs.rmSync(target,{recursive:true,force:true});
      }
    }
  } finally {
    fs.rmSync(work,{recursive:true,force:true});
  }
}

