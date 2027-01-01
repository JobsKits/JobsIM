#requires -Version 7.0
# JobsRelayKits · 部署 · Windows
# 面向当前用户，生产托管采用计划任务。无须修改系统执行策略。
$ErrorActionPreference = 'Stop'
$DefaultAction = 'deploy'
$Project = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../..'))
if ($env:JOBS_DEPLOY_ROOT -and !$env:JR_BUNDLE) {
    if (![IO.Path]::IsPathFullyQualified($env:JOBS_DEPLOY_ROOT)) { throw 'JOBS_DEPLOY_ROOT 需要项目根目录的绝对路径' }
    $Project = [IO.Path]::GetFullPath($env:JOBS_DEPLOY_ROOT)
}
$Source = Join-Path $Project '项目代码'
$Base = $env:JR_HOME ?? (Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'JobsRelayKits')
$Action = $DefaultAction
$Mode = 'debug'
$Interactive = $args.Count -eq 0
$CheckOnly = $false
$Site = $false
$Offline = $false
$Prepare = $false
$Reconfigure = $false
function Test-RelayConsoleColor {
    return $Host.Name -eq 'ConsoleHost' -and
        ($env:OS -eq 'Windows_NT' -or $env:TERM) -and $env:TERM -ne 'dumb' -and
        $null -eq [Environment]::GetEnvironmentVariable('NO_COLOR', 'Process') -and
        $env:PLAIN_OUTPUT -ne '1' -and $env:IS_SOURCETREE_RUNTIME -ne '1' -and
        !([Environment]::GetEnvironmentVariables('Process').Keys -match '^(SOURCETREE|SOURCE_TREE)')
}

$CanColor = ![Console]::IsOutputRedirected -and (Test-RelayConsoleColor)
$ServiceTouched = $false
$OldRunning = $false
$WasDraining = $false
$DrainedByUs = $false
$Committed = $false
$Started = $null
$Old = $null
$Lock = $null
$PidRecord = $null
$PortLock = $null
$SavedPorts = @{}
foreach ($key in 'JR_PORT','JR_API_PORT','JR_TLS_PORT','JR_MIN_PORT','JR_MAX_PORT') {
    $SavedPorts[$key] = [Environment]::GetEnvironmentVariable($key)
}

# 仅在最终输出处标记数字，日志和抛出的异常保留原文。
function Format-JobsExitCode([string]$Text, [switch]$ToError) {
    if ($Text -notmatch '退出码' -or !(Test-RelayConsoleColor) -or
        ($ToError -and [Console]::IsErrorRedirected) -or
        !$Host.UI.SupportsVirtualTerminal -or
        ($PSVersionTable.PSVersion -ge [version]'7.2' -and $PSStyle.OutputRendering -eq 'PlainText')) {
        return $Text
    }
    $esc = [string][char]27
    return [regex]::Replace($Text, '(退出码[\s：:=为]*)(-?[0-9]+)', {
        param($item)
        $number = $item.Groups[2].Value
        $tone = if ($number -match '^-?0+$') { '32' } else { '31' }
        $item.Groups[1].Value + $esc + '[1;' + $tone + 'm' + $number + $esc + '[0m'
    })
}

function Show-Complete([string]$Message) {
    if ($CanColor) { Write-Host $Message -ForegroundColor Green }
    else { Write-Host $Message }
}

function Read-Choice([string]$Title,[string[]]$Choices) {
    if ([Console]::IsInputRedirected -or !(Get-Command fzf -ErrorAction SilentlyContinue)) {
        throw '请先安装 fzf，或在终端显式指定命令行参数'
    }
    $menuEnv = @{}
    try {
        foreach ($name in 'FZF_DEFAULT_COMMAND','FZF_DEFAULT_OPTS_FILE','FZF_DEFAULT_OPTS') {
            $menuEnv[$name] = [Environment]::GetEnvironmentVariable($name,'Process')
            Remove-Item "Env:$name" -ErrorAction SilentlyContinue
        }
        $null = & fzf --version
        if ($LASTEXITCODE -ne 0) { throw 'fzf 不可用' }
        $selection = $Choices | & fzf --no-sort --layout=reverse --bind='tab:down,shift-tab:up' --color='header:red:bold' --header="$Title · ↑↓ 选择，回车确认，Esc / Ctrl+C 取消"
        if ($LASTEXITCODE -ne 0 -or !$selection) { throw '操作已取消' }
        return $selection
    } finally {
        foreach ($name in $menuEnv.Keys) {
            [Environment]::SetEnvironmentVariable($name,$menuEnv[$name],'Process')
        }
    }
}

function Read-Confirmation([string]$Text) {
    if ([Console]::IsInputRedirected) { throw '需要交互终端' }
    if ($CanColor) { Write-Host "$Text " -ForegroundColor Red -NoNewline }
    else { Write-Host "$Text " -NoNewline }
    $answer = [Console]::ReadLine()
    if ($null -eq $answer) { throw '输入已结束' }
    return $answer
}

function Confirm-Risk([string]$Message) {
    if ((Read-Confirmation "$Message，输入 YES 确认") -cne 'YES') { throw '已取消' }
}

function Invoke-Checked([string]$Path,[string[]]$Arguments) {
    & $Path @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Path 未完成，退出码 $LASTEXITCODE" }
}

function Select-Node([string]$Requested,[bool]$Explicit) {
    $script:Root = $Base
    $script:Instance = ''
    $script:OwnerKey = 'JobsRelayKits/1'
    $script:ModeKey = $Mode
    $script:Label = "JobsRelayKits-$Mode"
    if ($Explicit -or $null -ne $env:JR_INSTANCE) {
        if ($Explicit -and $null -ne $env:JR_INSTANCE -and $Requested -cne $env:JR_INSTANCE) {
            throw 'JR_INSTANCE 与命令行节点不一致'
        }
        $script:Instance = if ($Explicit) { $Requested } else { $env:JR_INSTANCE }
        if ($Instance -cnotmatch '\A[a-z][a-z0-9-]{0,31}\z' -or $Instance.EndsWith('-') -or
            $Instance -match '^(default|aux|con|nul|prn|com[1-9]|lpt[1-9])$') { throw '节点名无效或属于保留名称' }
        $script:Base = Join-Path $Root "nodes/$Instance"
        $script:OwnerKey += "/$Instance/$Mode"
        $script:Label += "-$Instance"
        $script:ModeKey += "/$Instance"
    }
    $script:Data = Join-Path $Base $Mode
    foreach ($path in $Root,(Join-Path $Root 'nodes'),$Base,$Data) {
        if ((Test-Path -LiteralPath $path) -and (Get-Item -Force -LiteralPath $path).LinkType) {
            throw '节点路径含有链接，拒绝接管'
        }
    }
    if ((Test-Path -LiteralPath $Data) -and ((Get-Item -LiteralPath "$Data/owner").LinkType -or
        [IO.File]::ReadAllText("$Data/owner") -cne $OwnerKey)) { throw '节点归属或运行模式不符' }
}

function Assert-Ports([object[]]$Values) {
    if ($Values.Count -ne 5) { throw '节点端口项缺失' }
    foreach ($n in $Values) {
        if ([string]$n -notmatch '\A[1-9][0-9]{0,4}\z' -or [int]$n -gt 65535) { throw '节点端口无效' }
    }
    $p,$api,$tls,$low,$high = [int[]]$Values
    if ($p -eq $api -or $p -eq $tls -or $api -eq $tls -or $low -lt 1024 -or $low -gt $high) {
        throw '节点监听端口重复或转发范围无效'
    }
    foreach ($n in $p,$api,$tls) {
        if ($n -ge $low -and $n -le $high) { throw '监听端口与本机转发范围相交' }
    }
}

function Get-NodePorts([string]$Location) {
    $file = Join-Path $Location 'config.json'
    if ((Get-Item -LiteralPath $Location).LinkType -or (Get-Item -LiteralPath "$file.sha256").LinkType -or
        (Get-FileDigest $file) -ne [IO.File]::ReadAllText("$file.sha256")) { throw '配置不可验证' }
    $cfg = [IO.File]::ReadAllText($file) | ConvertFrom-Json
    $values = @($cfg.port,$cfg.api_port,$cfg.tls_port,$cfg.min_port,$cfg.max_port)
    Assert-Ports $values
    return [int[]]$values
}

function Assert-PeerPorts([int[]]$Proposed) {
    $dirs = @()
    if ($Instance) { $dirs += $Root }
    $nodes = Join-Path $Root 'nodes'
    if (Test-Path -LiteralPath $nodes) {
        if ((Get-Item -LiteralPath $nodes).LinkType) { throw '节点路径含有链接' }
        foreach ($item in Get-ChildItem -LiteralPath $nodes -Directory -Force) {
            if ($item.LinkType) { throw '相邻节点是链接' }
            $dirs += $item.FullName
        }
    }
    foreach ($dir in $dirs) {
        foreach ($kind in 'debug','production') {
            $peer = Join-Path $dir $kind
            $pointer = Join-Path $peer 'current'
            if ($peer -eq $Data -or !(Test-Path -LiteralPath $pointer)) { continue }
            $owner = 'JobsRelayKits/1'
            if ($dir -ne $Root) { $owner += "/$([IO.Path]::GetFileName($dir))/$kind" }
            if ((Get-Item -LiteralPath $peer).LinkType -or (Get-Item -LiteralPath $pointer).LinkType -or
                (Get-Item -LiteralPath "$peer/owner").LinkType -or
                [IO.File]::ReadAllText("$peer/owner") -cne $owner) { throw "相邻实例归属异常 $peer" }
            $id = [IO.File]::ReadAllText($pointer)
            if ($id -cnotmatch '\Abuild\.[a-f0-9]{32}\z') { throw '相邻版本索引损坏' }
            $ports = Get-NodePorts (Join-Path $peer $id)
            $conflict = $Proposed[3] -le $ports[4] -and $ports[3] -le $Proposed[4]
            foreach ($n in $Proposed[0..2]) {
                if ($n -in $ports[0..2] -or ($n -ge $ports[3] -and $n -le $ports[4])) { $conflict = $true }
            }
            foreach ($n in $ports[0..2]) {
                if ($n -ge $Proposed[3] -and $n -le $Proposed[4]) { $conflict = $true }
            }
            if ($conflict) { throw "监听端口或转发范围与 $peer 冲突，原实例未切换" }
        }
    }
}

function Initialize-Ports {
    $values = @($env:JR_PORT,$env:JR_API_PORT,$env:JR_TLS_PORT,$env:JR_MIN_PORT,$env:JR_MAX_PORT)
    $given = @($values | Where-Object { $null -ne $_ }).Count
    $existing = if ($Old -and ($Instance -or $Mode -eq 'production')) { Get-NodePorts $Old }
    if ($null -ne $env:JR_PORT_BASE) {
        if ($given -or $env:JR_PORT_BASE -notmatch '\A[1-9][0-9]{3,4}\z' -or
            [int]$env:JR_PORT_BASE -lt 1024 -or [int]$env:JR_PORT_BASE -gt 65426) {
            throw 'JR_PORT_BASE 需要 1024 至 65426 的整数，不能与五项端口同时设置'
        }
        $n = [int]$env:JR_PORT_BASE
        $values = @($n,($n+1),($n+2),($n+10),($n+109))
    } elseif (!$given -and $existing) {
        $values = $existing
    } elseif ($Instance -and $given -ne 5) {
        throw '命名节点请设置 JR_PORT_BASE 或完整的五项端口'
    } elseif (!$Instance) {
        $defaults = @(3478,7080,5349,49152,51999)
        for ($i=0; $i -lt 5; ++$i) { $values[$i] ??= $defaults[$i] }
    }
    if ($existing -and $Mode -eq 'production' -and !$Reconfigure) {
        if ($Instance -and ($existing -join ',') -ne ($values -join ',')) { throw '调整线上端口须 --reconfigure' }
        $values = $existing
    }
    Assert-Ports $values
    Assert-PeerPorts $values
    $env:JR_PORT,$env:JR_API_PORT,$env:JR_TLS_PORT,$env:JR_MIN_PORT,$env:JR_MAX_PORT = $values
    Write-Host "服务名 $Label · UDP/TCP $env:JR_PORT · API $env:JR_API_PORT · TLS $env:JR_TLS_PORT · 转发范围 $env:JR_MIN_PORT 至 $env:JR_MAX_PORT"
}

function Get-FileDigest([string]$Location) {
    if ((Get-Item -LiteralPath $Location).LinkType) { throw '拒绝非普通制品文件' }
    return (Get-FileHash -LiteralPath $Location -Algorithm SHA256).Hash
}

function Test-Revision([string]$Location) {
    if ((Get-Item -LiteralPath $Location).LinkType) { throw '拒绝链接目录' }
    $cfg = Get-Content -Raw -LiteralPath "$Location/config.json" | ConvertFrom-Json
    if ($cfg.production -isnot [bool] -or $cfg.production -ne ($Mode -eq 'production')) { throw '配置模式不匹配' }
    foreach ($item in 'jobs-relay.exe','jobs-mesh.exe','config.json') {
        $path = Join-Path $Location $item
        if ((Get-FileDigest $path) -ne [IO.File]::ReadAllText("$path.sha256")) {
            throw '部署文件被修改，请核对原始实例'
        }
    }
}

function Get-Revision([string]$Name) {
    $pointer = Join-Path $Data $Name
    if (!(Test-Path -LiteralPath $pointer)) { return }
    if ((Get-Item -LiteralPath $pointer).LinkType) { throw '拒绝链接索引' }
    $id = [IO.File]::ReadAllText($pointer)
    if ($id -cnotmatch '^build\.[a-f0-9]{32}$') { throw '版本记录无效' }
    $location = Join-Path $Data $id
    Test-Revision $location
    return $location
}

function Set-Revision([string]$Name,[string]$Location) {
    $pointer = Join-Path $Data $Name
    [IO.File]::WriteAllText("$pointer.new",[IO.Path]::GetFileName($Location))
    [IO.File]::Move("$pointer.new",$pointer,$true)
}

function Get-RegisteredTask([string]$Location) {
    $jobs = @(Get-ScheduledTask -TaskPath '\' -ErrorAction Stop | Where-Object TaskName -eq $Label)
    if (!$jobs.Count) { return }
    if (!$Location -or $jobs.Count -ne 1 -or $jobs[0].Actions.Count -ne 1) {
        throw '存在未知计划任务，请核查归属'
    }
    $entry = $jobs[0].Actions[0]
    $expected = 'serve --config "' + (Join-Path $Location 'config.json') + '"'
    if ($entry.Execute -ne (Join-Path $Location 'jobs-relay.exe') -or
        $entry.WorkingDirectory -ne $Location -or
        $entry.Arguments -notin @($expected, "$expected --production")) {
        throw '计划任务的程序、参数或目录不符'
    }
    return $jobs[0]
}

function Get-PayloadDigest([string]$Location) {
    Test-Revision $Location
    $files = @('jobs-relay.exe','jobs-mesh.exe','config.json')
    if (Test-Path -LiteralPath "$Location/site") {
        if ((Get-Item -LiteralPath "$Location/site").LinkType) { throw '官网目录是链接' }
        foreach ($item in Get-ChildItem -LiteralPath "$Location/site" -Recurse -Force) {
            if ($item.LinkType) { throw '静态目录不允许链接文件' }
            if (!$item.PSIsContainer) { $files += [IO.Path]::GetRelativePath($Location, $item.FullName) }
        }
    }
    $items = foreach ($name in $files | Sort-Object -Culture 'en-US' -CaseSensitive) {
        "$name $(Get-FileDigest (Join-Path $Location $name))"
    }
    $bytes = [Text.Encoding]::UTF8.GetBytes($ModeKey + '|' + ($items -join '|'))
    return [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes))
}

function Copy-Payload([string]$Location,[string]$OutDir) {
    $null = New-Item -ItemType Directory -Path $OutDir
    foreach ($item in 'jobs-relay.exe','jobs-mesh.exe','config.json') {
        Copy-Item -LiteralPath "$Location/$item","$Location/$item.sha256" -Destination $OutDir
    }
    if (Test-Path -LiteralPath "$Location/site") {
        Copy-Item -LiteralPath "$Location/site" -Destination "$OutDir/site" -Recurse
    }
}

function Backup-Revision([string]$Location) {
    $expected = Get-PayloadDigest $Location
    $root = Join-Path $Base "backups/$Mode"
    foreach ($dir in (Join-Path $Base 'backups'),$root) {
        if (!(Test-Path -LiteralPath $dir)) { $null = New-Item -ItemType Directory -Path $dir }
        if ((Get-Item -LiteralPath $dir).LinkType) { throw '拒绝链接目录' }
    }
    $id = [Guid]::NewGuid().ToString('N')
    $dest = Join-Path $root $id
    Copy-Payload $Location $dest
    if ((Get-PayloadDigest $dest) -ne $expected -or (Get-PayloadDigest $Location) -ne $expected) {
        throw '备份前后校验不一致'
    }
    [IO.File]::WriteAllText("$root/$id.tmp","$id $expected")
    [IO.File]::Move("$root/$id.tmp","$root/latest",$true)
    $script:BackupHash = $expected
    Show-Complete "已备份配置与程序 $dest，外部证书需单独保管"
}

function Get-RustReady {
    if (!(Get-Command rustc -ErrorAction SilentlyContinue) -or !(Get-Command cargo -ErrorAction SilentlyContinue)) { return $false }
    $version = & rustc --version
    if ($LASTEXITCODE -ne 0 -or $version -notmatch 'rustc (\d+\.\d+\.\d+)') { return $false }
    return [version]$Matches[1] -ge [version]'1.89.0'
}

function Initialize-Toolchain {
    $latest = $null
    if (!$Offline) {
        try {
            $toml = Invoke-RestMethod 'https://static.rust-lang.org/dist/channel-rust-stable.toml' -TimeoutSec 8
            if ($toml -match '(?m)^\[pkg\.rust\]\s+version = "(\d+\.\d+\.\d+) ') { $latest = $Matches[1] }
        } catch { Write-Warning '查询 Rust 稳定版失败' }
    }
    Write-Host "Rust 官方稳定版 $($latest ?? '未知')，最低 1.89"
    if ($Interactive -and !$CheckOnly -and !$Offline) {
        $Prepare = (Read-Choice '准备 Rust' @('复用可用工具链','获取稳定版')) -eq '获取稳定版'
    }
    if (!$CheckOnly -and $Prepare) {
        if (!$latest) { throw '需要在线核实稳定版版本' }
        $target = switch ([Runtime.InteropServices.RuntimeInformation]::OSArchitecture) {
            X64 { 'x86_64-pc-windows-msvc' }
            Arm64 { 'aarch64-pc-windows-msvc' }
            default { throw '请预装所需 Rust 工具链' }
        }
        $url = "https://static.rust-lang.org/rustup/dist/$target/rustup-init.exe"
        $tools = Join-Path $Base "tools/$target/$latest"
        $null = New-Item -ItemType Directory -Force -Path $tools
        $env:CARGO_HOME = Join-Path $tools 'cargo'
        $env:RUSTUP_HOME = Join-Path $tools 'rustup'
        $env:PATH = "$(Join-Path $env:CARGO_HOME 'bin');$env:PATH"
        if (!(Test-Path -LiteralPath "$env:CARGO_HOME/bin/rustc.exe")) {
            $installer = Join-Path $tools 'rustup-init.exe'
            Write-Host "用户级 Rust · $url → $tools"
            Invoke-WebRequest $url -OutFile $installer
            $hash = ((Invoke-RestMethod "$url.sha256") -split '\s+')[0]
            if ((Get-FileDigest $installer) -ne $hash) { throw '安装包校验失败' }
            Invoke-Checked $installer @('-y','--no-modify-path','--profile','minimal','--default-toolchain',$latest)
            Remove-Item -LiteralPath $installer
        }
        $env:RUSTUP_TOOLCHAIN = $latest
    }
    if (!(Get-RustReady)) { throw '需要 Rust 1.89+ 与 Cargo，可指定 --prepare' }
    Invoke-Checked rustc @('--version')
    Invoke-Checked cargo @('--version')
    if (!(Get-Command cl.exe -ErrorAction SilentlyContinue) -and !(Get-Command clang-cl.exe -ErrorAction SilentlyContinue)) {
        throw '请在带 C++ 工具链的 Visual Studio Developer PowerShell 内执行'
    }
    foreach ($part in 'mesh','relay') {
        foreach ($item in 'Cargo.lock','Cargo.toml') {
            if (!(Test-Path -LiteralPath (Join-Path $Source "$part/$item"))) { throw "缺少 $part/$item" }
        }
    }
    if ($Site) {
        Invoke-Checked node.exe @('--version')
        Invoke-Checked npm.cmd @('--version')
        if (!(Test-Path -LiteralPath "$Project/.官网/package-lock.json")) { throw '缺少官网锁文件' }
    }
}

function Test-Environment {
    Initialize-Ports
    Write-Host "JobsRelayKits · $Mode · $([Runtime.InteropServices.RuntimeInformation]::OSDescription) · $Data"
    if (!$IsWindows) { throw '需要 Windows 主机' }
    if ($Mode -eq 'production') {
        $null = Get-Command Register-ScheduledTask
        if (!$Old -or $Reconfigure) {
            if (!$env:JR_RELAY_IP -or !$env:JR_CERT -or !$env:JR_KEY) { throw '需填写 JR_RELAY_IP、JR_CERT、JR_KEY' }
            foreach ($pem in $env:JR_CERT,$env:JR_KEY) {
                if (![IO.Path]::IsPathFullyQualified($pem) -or ![IO.File]::Exists($pem)) { throw '证书和密钥需可访问的绝对路径' }
            }
        }
    } elseif (($env:JR_RELAY_IP -and $env:JR_RELAY_IP -ne '127.0.0.1') -or $env:JR_PUBLIC_IP) {
        throw '调试仅允许回环地址'
    }
    if ($env:JR_BUNDLE) {
        if (![IO.Path]::IsPathFullyQualified($env:JR_BUNDLE) -or $Site) { throw '预构建模式需绝对路径，官网请用源码模式' }
        if ((Get-FileDigest "$env:JR_BUNDLE/jobs-relay.exe") -ne $env:JR_RELAY_SHA256 -or
            (Get-FileDigest "$env:JR_BUNDLE/jobs-mesh.exe") -ne $env:JR_MESH_SHA256) { throw '制品校验失败' }
    } else { Initialize-Toolchain }
    Show-Complete '环境体检通过，尚未验证转发'
}

function Restore-Revision {
    $root = Join-Path $Base "backups/$Mode"
    foreach ($item in (Join-Path $Base 'backups'),$root,"$root/latest") {
        if ((Get-Item -LiteralPath $item).LinkType) { throw '拒绝链接目录或索引' }
    }
    $saved = [IO.File]::ReadAllText("$root/latest")
    if ($saved -notmatch '^([0-9a-f]{32}) ([0-9a-f]{64})$') { throw '缺少可验证备份' }
    $src = Join-Path $root $Matches[1]
    $expected = $Matches[2]
    if ((Get-PayloadDigest $src) -ne $expected) { throw '备份内容已变化' }
    Confirm-Risk "从 $src 恢复程序及旧凭据，请确认版本和密钥仍可使用"
    $dest = Join-Path $Data "build.$([Guid]::NewGuid().ToString('N'))"
    Copy-Payload $src $dest
    if ((Get-PayloadDigest $dest) -ne $expected) { throw '备份复制后复验失败' }
    Set-LocalSite $dest
    return $dest
}

function Set-LocalSite([string]$Location) {
    # 计划任务不继承调用进程的环境，按新目录重写静态路径，保留原凭据。
    $cfg = Join-Path $Location 'config.json'
    $value = Get-Content -Raw -LiteralPath $cfg | ConvertFrom-Json -Depth 16
    $next = if (Test-Path -LiteralPath "$Location/site") { Join-Path $Location 'site' } else { $null }
    if ($value.site_dir -ne $next) {
        $value.site_dir = $next
        [IO.File]::WriteAllText($cfg,($value | ConvertTo-Json -Depth 16))
        [IO.File]::WriteAllText("$cfg.sha256",(Get-FileDigest $cfg))
    }
}

function Start-Handoff {
    $task = Get-RegisteredTask $Old
    if (!$task -or $task.State -ne 'Running') { return }
    if ($Action -eq 'deploy' -and !$Reconfigure -and
        (Get-PayloadDigest $Old) -eq (Get-PayloadDigest $Stage)) {
        Show-RevisionStatus $Old | Out-Host
        Show-Complete '线上版本、配置和静态资源相同，复用当前服务'
        return $true
    }
    $state = Invoke-Checked "$Old/jobs-relay.exe" @('status','--config',"$Old/config.json",'--production') | ConvertFrom-Json
    if ($state.draining -isnot [bool]) { throw '无法确认原服务状态' }
    $script:OldRunning = $true
    $script:WasDraining = $state.draining
    if (!$state.draining) {
        Invoke-Checked "$Old/jobs-relay.exe" @('drain','--config',"$Old/config.json",'--production') | Out-Null
        $script:DrainedByUs = $true
    }
    for ($i=0; $i -lt 15; $i++) {
        $state = Invoke-Checked "$Old/jobs-relay.exe" @('status','--config',"$Old/config.json",'--production') | ConvertFrom-Json
        if (!$state.draining) { throw '排空状态已变化' }
        if ($state.active -eq 0) { return }
        Start-Sleep -Seconds 1
    }
    throw '仍有活动分配，取消升级'
}

function New-Revision {
    $revision = Join-Path $Data "build.$([Guid]::NewGuid().ToString('N'))"
    $null = New-Item -ItemType Directory -Path $revision
    $flags = @()
    if ($Offline) { $flags += '--offline' }
    foreach ($unit in 'relay','mesh') {
        $target = Join-Path $Base "cache/$([Runtime.InteropServices.RuntimeInformation]::OSArchitecture)/$unit"
        $binary = "jobs-$unit.exe"
        if (!$env:JR_BUNDLE) {
            Write-Host "构建 $unit · $target"
            Invoke-Checked cargo (@('build','--release','--locked','--manifest-path',"$Source/$unit/Cargo.toml",'--target-dir',$target)+$flags) | Out-Host
            $src = Join-Path $target "release/$binary"
        } else { $src = Join-Path $env:JR_BUNDLE $binary }
        Copy-Item -LiteralPath $src -Destination "$revision/$binary"
        if ($env:JR_BUNDLE) {
            $hash = if ($unit -eq 'relay') { $env:JR_RELAY_SHA256 } else { $env:JR_MESH_SHA256 }
            if ((Get-FileDigest "$revision/$binary") -ne $hash) { throw '制品复制后校验失败' }
        }
    }
    if ($Site) {
        $env:JOBS_RELAY_ROOT = $Project
        $web = Join-Path $Project '.官网'
        $scratch = Join-Path $Base "cache/web/$([Guid]::NewGuid().ToString('N'))"
        $null = New-Item -ItemType Directory -Path $scratch
        $siteSource = Join-Path $scratch '.官网'
        $null = New-Item -ItemType Directory -Path $siteSource
        Get-ChildItem -LiteralPath $web -Force | Where-Object { $_.Name -notin 'dist','node_modules','.git' } |
            Copy-Item -Destination $siteSource -Recurse
        Push-Location -LiteralPath $siteSource
        try {
            Invoke-Checked npm.cmd (@('ci','--no-audit','--no-fund')+$flags) | Out-Host
            Invoke-Checked npm.cmd @('run','build') | Out-Host
        } finally { Pop-Location }
        Copy-Item -LiteralPath "$scratch/Build/Website" -Recurse -Destination "$revision/site"
        if (!(Test-Path -LiteralPath "$revision/site/index.html")) { throw '缺少官网产物' }
        Remove-Item -LiteralPath $scratch -Recurse -Force
    }
    Invoke-Checked "$revision/jobs-mesh.exe" @('demo') | Out-Null
    $env:JR_SITE_DIR = if ($Site) { Join-Path $revision 'site' } else { $null }
    if ($Old -and $Mode -eq 'production' -and !$Reconfigure) {
        if (!$Site -and (Test-Path -LiteralPath "$Old/site")) { throw '移除线上官网须 --reconfigure' }
        Copy-Item -LiteralPath "$Old/config.json" -Destination "$revision/config.json"
        Set-LocalSite $revision
    } else {
        $initArgs = @('init','--config',"$revision/config.json")
        if ($Mode -eq 'production') { $initArgs += '--production' }
        Invoke-Checked "$revision/jobs-relay.exe" $initArgs | Out-Null
    }
    foreach ($item in 'jobs-relay.exe','jobs-mesh.exe','config.json') {
        [IO.File]::WriteAllText("$revision/$item.sha256",(Get-FileDigest "$revision/$item"))
    }
    Test-Revision $revision
    return $revision
}

function Stop-Revision([string]$Location) {
    if (!$Location) { return }
    if ($Mode -eq 'production') {
        $task = Get-RegisteredTask $Location
        if (!$task) { return }
        if ($task.State -eq 'Running') { Stop-ScheduledTask -InputObject $task }
        Unregister-ScheduledTask -InputObject $task -Confirm:$false
        if (Get-RegisteredTask $Location) { throw '旧服务未解除注册' }
    } elseif (Test-Path -LiteralPath "$Location/run.json") {
        $id = Get-Content -Raw -LiteralPath "$Location/run.json" | ConvertFrom-Json
        $proc = Get-Process -Id $id.pid -ErrorAction SilentlyContinue
        if (!$proc) { return }
        if ($proc.Path -ne (Join-Path $Location 'jobs-relay.exe') -or $proc.StartTime.Ticks -ne $id.started) {
            throw 'PID 或启动时间已变，未接管'
        }
        $proc.Kill()
        if (!$proc.WaitForExit(8000)) { throw '原服务退出超时' }
    }
}

function Start-Revision([string]$Location) {
    Test-Revision $Location
    $binary = Join-Path $Location 'jobs-relay.exe'
    $config = Join-Path $Location 'config.json'
    $svcArgs = 'serve --config "' + $config + '"'
    if ($Mode -eq 'production') {
        $svcArgs += ' --production'
        $run = New-ScheduledTaskAction -Execute $binary -Argument $svcArgs -WorkingDirectory $Location
        $principal = New-ScheduledTaskPrincipal -UserId ([Security.Principal.WindowsIdentity]::GetCurrent().Name) -LogonType Interactive
        $settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -AllowStartIfOnBatteries
        if (Get-ScheduledTask -TaskName $Label -TaskPath '\' -ErrorAction SilentlyContinue) { throw '已存在同名计划任务' }
        $null = Register-ScheduledTask -TaskName $Label -Action $run -Principal $principal -Settings $settings
        Start-ScheduledTask -TaskName $Label
    } else {
        $script:Started = Start-Process -FilePath $binary -ArgumentList $svcArgs -PassThru -NoNewWindow `
            -RedirectStandardOutput "$Location/relay.log" -RedirectStandardError "$Location/error.log"
        @{ pid=$Started.Id; started=$Started.StartTime.Ticks } | ConvertTo-Json |
            Set-Content -LiteralPath "$Location/run.json"
    }
}

function Assert-InstanceOwner([string]$Location) {
    if ($Mode -ne 'debug') {
        if ((Get-RegisteredTask $Location).State -ne 'Running') { throw '目标计划任务未运行' }
        return
    }
    $record = Get-Content -Raw -LiteralPath "$Location/run.json" | ConvertFrom-Json
    $process = Get-Process -Id $record.pid -ErrorAction SilentlyContinue
    if (!$process -or $process.Path -ne (Join-Path $Location 'jobs-relay.exe') -or
        $process.StartTime.Ticks -ne $record.started) {
        throw '调试进程已停止或实例身份不符'
    }
}

function Show-RevisionStatus([string]$Location) {
    Assert-InstanceOwner $Location
    $snapshot = Invoke-Checked "$Location/jobs-relay.exe" @('status','--config',"$Location/config.json") |
        ConvertFrom-Json
    if ($snapshot.draining -isnot [bool] -or $snapshot.active -isnot [long] -and $snapshot.active -isnot [int] -or
        $snapshot.active -lt 0) { throw '无法读取节点状态' }
    [ordered]@{draining=$snapshot.draining;active=$snapshot.active} | ConvertTo-Json -Compress
    # 排空会拒绝探针申请的新分配，此时只返回状态与存量。
    if (!$snapshot.draining) { Test-Running $Location }
}

function Test-Running([string]$Location) {
    $binary = Join-Path $Location 'jobs-relay.exe'
    $cfg = Join-Path $Location 'config.json'
    for ($n=0; $n -lt 12; ++$n) {
        if ($Started -and $Started.HasExited) { break }
        $flags = @()
        if ($Mode -eq 'production') {
            $flags += '--production'
            if ((Get-RegisteredTask $Location).State -ne 'Running') { Start-Sleep -Milliseconds 500; continue }
        }
        & $binary check --config $cfg @flags 2>$null
        if ($LASTEXITCODE -eq 0) {
            $port = (Get-Content -LiteralPath $cfg -Raw | ConvertFrom-Json).api_port
            foreach ($address in '/', '/demo', '/site/') {
                if ($address -eq '/demo' -and $Mode -ne 'debug') { continue }
                if ($address -eq '/site/' -and !(Test-Path -LiteralPath "$Location/site")) { continue }
                $url = "http://127.0.0.1:$port$address"
                $result = Invoke-WebRequest $url -NoProxy -TimeoutSec 5
                Show-Complete $url
                if ($Interactive -and $Mode -eq 'debug' -and $address -eq '/site/') { Start-Process $url }
            }
            if ($Mode -eq 'production') { Write-Host '{"acceptance":"pending-external"}' }
            Show-Complete '节点探针通过。公网转发仍须从异机验证。'
            return
        }
        Start-Sleep -Milliseconds 500
    }
    throw '启动或业务探针失败'
}

function Invoke-Deployment {
    if (!$IsWindows) { throw '仅支持 Windows 主机' }
    if (![IO.Path]::IsPathFullyQualified($Base)) { throw 'JR_HOME 必须是绝对路径' }
    if ($CheckOnly) {
        $script:Old = Get-Revision 'current'
        if ($DefaultAction -eq 'deploy') { Test-Environment }
        else { Show-Complete "只读实例检查 · $Data" }
        return
    }
    if (!(Test-Path -LiteralPath $Data) -and $Action -notin 'deploy','restore') {
        if ($Action -in 'stop','remove') {
            if ($Mode -eq 'production') { $null=Get-RegisteredTask '' }
            Show-Complete '无已登记实例'; return
        }
        throw '无已登记实例'
    }
    if (!(Test-Path -LiteralPath $Base)) {
        $null = New-Item -ItemType Directory -Path $Base
        $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User
        $acl = Get-Acl -LiteralPath $Base
        $acl.SetAccessRuleProtection($true,$false)
        $acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new($sid,'FullControl','ContainerInherit,ObjectInherit','None','Allow'))
        Set-Acl -LiteralPath $Base -AclObject $acl
    }
    if ((Get-Item -LiteralPath $Base).LinkType) { throw '拒绝接管链接目录' }
    $script:Lock = [IO.File]::Open((Join-Path $Base "$Mode.lock"),'OpenOrCreate','ReadWrite','None')
    if (!(Test-Path -LiteralPath $Data)) {
        $null = New-Item -ItemType Directory -Path $Data
        $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User
        $acl = Get-Acl -LiteralPath $Data
        $acl.SetAccessRuleProtection($true,$false)
        $acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new($sid,'FullControl','ContainerInherit,ObjectInherit','None','Allow'))
        Set-Acl -LiteralPath $Data -AclObject $acl
        [IO.File]::WriteAllText("$Data/owner",$OwnerKey)
    }
    if ((Get-Item -LiteralPath $Data).LinkType -or (Get-Item -LiteralPath "$Data/owner").LinkType -or [IO.File]::ReadAllText("$Data/owner") -cne $OwnerKey) {
        throw '拒绝接管未知实例'
    }
    $script:Old = Get-Revision 'current'
    if (!$Old -and $Mode -eq 'production' -and $Action -in 'stop','remove') { $null=Get-RegisteredTask '' }
    switch ($Action) {
        status { if (!$Old) { throw '没有已部署版本' }; Show-RevisionStatus $Old; return }
        resume { if (!$Old) { throw '没有已部署版本' }; Assert-InstanceOwner $Old; Invoke-Checked "$Old/jobs-relay.exe" @('resume','--config',"$Old/config.json"); return }
        drain { if (!$Old) { throw '没有已部署版本' }; Assert-InstanceOwner $Old; Invoke-Checked "$Old/jobs-relay.exe" @('drain','--config',"$Old/config.json"); return }
        backup { if (!$Old) { throw '没有已部署版本' }; Backup-Revision $Old; return }
        stop { Stop-Revision $Old; Show-Complete '停止完成，配置保留'; return }
        remove {
            if (!$Old) { Show-Complete '无已登记实例'; return }
            Confirm-Risk "将备份并移出 $Data"
            Backup-Revision $Old
            Stop-Revision $Old
            if ((Get-PayloadDigest $Old) -ne $BackupHash) { throw '快照已变化，保留原实例' }
            $archive = Join-Path $Base "removed.$([Guid]::NewGuid().ToString('N'))"
            Move-Item -LiteralPath $Data -Destination $archive
            Show-Complete "已移出本机实例。归档保留在 $archive"
            return
        }
        restart {
            if (!$Old) { throw '没有已验证版本' }
            if ($Mode -eq 'production') { Confirm-Risk "原配置重启 $Old" }
            $script:Stage = $Old
        }
        restore { $script:Stage = Restore-Revision }
        rollback {
            $script:Stage = Get-Revision 'previous'
            if (!$Old -or !$Stage) { throw '不存在可校验的上一版' }
            Confirm-Risk "切换至 $Stage 并恢复对应配置"
        }
        deploy {
            Test-Environment
            if ($Mode -eq 'production') { Confirm-Risk '请核实证书、防火墙与监听范围。将启动线上中继' }
            $script:Stage = New-Revision
        }
        default { throw '不支持的操作' }
    }
    # 同一运行根仅在交接至提交阶段串行，避免并发认领相同端口。
    $portFile = Join-Path $Root '.ports.lock'
    if ((Test-Path -LiteralPath $portFile) -and (Get-Item -Force -LiteralPath $portFile).LinkType) { throw '端口锁归属不明' }
    for ($attempt=0; $attempt -lt 120; ++$attempt) {
        try {
            $script:PortLock = [IO.File]::Open($portFile,'OpenOrCreate','ReadWrite','None')
            break
        } catch [IO.IOException] {
            Start-Sleep -Milliseconds 250
        }
    }
    if (!$PortLock) { throw '另一节点仍在交接，请稍后重试' }
    Assert-PeerPorts (Get-NodePorts $Stage)
    $prior = Get-Revision 'previous'
    if ($Mode -eq 'production' -and (Start-Handoff)) { return }
    Stop-Revision $Old
    $script:ServiceTouched = $true
    Start-Revision $Stage
    Test-Running $Stage
    if ($Stage -ne $Old) {
        if ($Old) { Set-Revision previous $Old }
        try { Set-Revision current $Stage }
        catch {
            if ($prior) { Set-Revision previous $prior }
            elseif ($Old) { Remove-Item -LiteralPath "$Data/previous" }
            throw
        }
    }
    $script:Committed = $true
    $PortLock.Dispose()
    $Lock.Dispose()
    if ($Mode -eq 'debug') {
        Show-Complete '关闭此运行终端，服务将结束'
        while (!$Started.WaitForExit(500)) { }
    } else { Show-Complete "计划任务 $Label 已注册，依赖用户登录会话" }
}

try {
    $instanceSet = $false
    $instanceArg = ''
    $modeSet = $false
    $opSet = $false
    if ($Interactive) {
        do {
            Show-Complete 'JobsRelayKits · 部署。部署构建当前用户独立版本，反部署保留数据。不改网络。'
            while ((Read-Confirmation '空回车继续，Ctrl+C 取消') -ne '') { }
            $target = Read-Choice '选择目标环境' @('本机调试','服务器线上','只读体检','上一步')
            if ($target -eq '上一步') { continue }
            $Mode = if ($target -eq '服务器线上') { 'production' } else { 'debug' }
            if ($target -eq '只读体检') { $CheckOnly = $true; break }
            if ($DefaultAction -eq 'deploy') {
                $choice = Read-Choice '选择部署内容' @('中继与组网工具','同时构建官网','检查当前实例','上一步')
                $Site = $choice -eq '同时构建官网'
                if ($choice -eq '检查当前实例') { $Action='status' }
            } else {
                $choice = Read-Choice '反部署范围' @('仅停止并保留','备份并移除实例','上一步')
                if ($choice -eq '备份并移除实例') { $Action='remove' }
            }
        } while ($choice -eq '上一步' -or $target -eq '上一步')
    }
    foreach ($arg in $args) {
        switch -Regex ($arg) {
            '^--instance=(.*)$' {
                if ($instanceSet) { throw '重复指定节点' }
                $instanceSet = $true; $instanceArg = $Matches[1]
            }
            '^--(debug|production)$' {
                if ($modeSet) { throw '模式冲突' }
                $modeSet = $true; $Mode = $Matches[1].ToLowerInvariant()
            }
            '^--(status|drain|resume|restart|restore|rollback|backup|stop|remove)$' {
                if ($opSet) { throw '操作冲突' }
                $opSet = $true; $Action = $Matches[1].ToLowerInvariant()
            }
            '^--check$' { $CheckOnly = $true }
            '^--site$' { $Site = $true }
            '^--prepare$' { $Prepare = $true }
            '^--reconfigure$' { $Reconfigure = $true }
            '^--offline$' { $Offline = $true }
            '^--help$' { Write-Host 'JobsRelayKits · 部署 · --instance=名称 或 JR_INSTANCE，初次设置 JR_PORT_BASE · --debug | --production · --site --check --offline --prepare --reconfigure --status --drain --resume --backup --restart --restore --rollback --stop --remove'; exit 0 }
            default { throw "不支持的参数 $arg" }
        }
    }
    if ($DefaultAction -eq 'stop' -and $Action -eq 'rollback') { throw '回滚请用部署入口' }
    if (!$CheckOnly -and !$Interactive -and !$modeSet -and $Action -eq 'deploy') { throw '部署须明确指定模式' }
    Select-Node $instanceArg $instanceSet
    Invoke-Deployment
} catch {
    [Console]::Error.WriteLine((Format-JobsExitCode $_.Exception.Message -ToError))
    exit 1
} finally {
    try {
        if ($Started -and !$Started.HasExited) { $Started.Kill(); $Started.WaitForExit() }
        if ($DrainedByUs -and !$ServiceTouched) {
            Assert-InstanceOwner $Old
            Invoke-Checked "$Old/jobs-relay.exe" @('resume','--config',"$Old/config.json",'--production') | Out-Null
        }
        if ($ServiceTouched -and !$Committed -and $Mode -eq 'production') {
            Stop-Revision $Stage
            if ($OldRunning) {
                Start-Revision $Old
                Test-Running $Old
                if ($WasDraining) {
                    Invoke-Checked "$Old/jobs-relay.exe" @('drain','--config',"$Old/config.json",'--production') | Out-Null
                }
                Show-Complete '已恢复并复验原服务'
            }
        }
    } finally {
        if ($PortLock) { $PortLock.Dispose() }
        if ($Lock) { $Lock.Dispose() }
        foreach ($key in $SavedPorts.Keys) { [Environment]::SetEnvironmentVariable($key,$SavedPorts[$key]) }
    }
}
