#requires -Version 7.0
# JobsRelayKits · 反部署 · Windows
# 面向当前用户，生产托管采用计划任务。无须修改系统执行策略。
$ErrorActionPreference = 'Stop'
$DefaultAction = 'stop'
$Project = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../..'))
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
        Show-Complete "只读实例检查 · $Data"
        return
    }
    if (!(Test-Path -LiteralPath $Data) -and $Action -ne 'deploy') {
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
        default {throw '请使用部署入口'}
    }
}

try {
    $instanceSet = $false
    $instanceArg = ''
    $modeSet = $false
    $opSet = $false
    if ($Interactive) {
        do {
            Show-Complete 'JobsRelayKits · 反部署。部署构建当前用户独立版本，反部署保留数据。不改网络。'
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
            '^--(status|drain|resume|rollback|backup|stop|remove)$' {
                if ($opSet) { throw '操作冲突' }
                $opSet = $true; $Action = $Matches[1].ToLowerInvariant()
            }
            '^--check$' { $CheckOnly = $true }
            '^--site$' { $Site = $true }
            '^--prepare$' { $Prepare = $true }
            '^--reconfigure$' { $Reconfigure = $true }
            '^--offline$' { $Offline = $true }
            '^--help$' { Write-Host 'JobsRelayKits · 反部署 · --instance=名称 或 JR_INSTANCE，初次设置 JR_PORT_BASE · --debug | --production · --check --status --drain --resume --backup --stop --remove'; exit 0 }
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
    if ($Lock) { $Lock.Dispose() }
}
