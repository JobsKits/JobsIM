# Windows 部署／反部署和独立入口共用的归零菜单与事务。

function Assert-ResetInstance {
    Assert-Owner
    $owner = Join-Path $State 'owner.json'
    $instance = Join-Path $State 'Application/instance.json'
    Assert-PlainPath $owner
    Assert-PlainPath $instance
    if (!(Test-Path -LiteralPath $owner -PathType Leaf) -or
        !(Test-Path -LiteralPath $instance -PathType Leaf) -or
        (Test-Path -LiteralPath (Join-Path $State 'Application/restore.pending')) -or
        (Test-Path -LiteralPath (Join-Path $State 'undo.json'))) {
        throw '没有可归零的完整受管调试实例，或原实例正在恢复／反部署。'
    }
    $origin = Read-Origin
    if ($origin.mode -cne 'local' -or $origin.undoStarted) {
        throw '本入口仅归零本机受管调试实例。'
    }
    $profile = Read-ManagedPgProfile
    if (!$profile -or !$profile.initialized) { throw '托管 PostgreSQL 不完整，未执行归零。' }
    $deployment = (Get-Content -LiteralPath $instance -Raw | ConvertFrom-Json).deploymentId
    if ($deployment -cnotmatch '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$') {
        throw '部署标识无效，未执行归零。'
    }
    return [pscustomobject]@{ origin = $origin; profile = $profile; deployment = $deployment }
}

# 接收精确确认词，错误输入留在原确认步骤。
function Confirm-DatabaseResetWithoutBackup {
    Clear-JobsConfigPendingInput
    $warningIcon = '⚠️  '
    $pointerIcon = '  👉  '
    $confirmation = '进行二次确认。← 回到上一页配置。'
    while ($true) {
        if (Test-JobsEnterChoiceColor) {
            Write-Host $warningIcon -NoNewline
            Write-Host '高危操作' -ForegroundColor Yellow -NoNewline
            Write-Host $pointerIcon -NoNewline
            Write-Host '输入大写' -ForegroundColor White -NoNewline
            Write-Host 'YES' -ForegroundColor Red -NoNewline
            Write-Host $confirmation -ForegroundColor White
        } else {
            Write-Host "${warningIcon}高危操作${pointerIcon}输入大写YES$confirmation"
        }
        $reply = Read-JobsConfigChoice '' -AllowBack -HideBackHint
        if ($reply.Back) { return 'back' }
        $answer = $reply.Answer
        if ($null -eq $answer) {
            if ($Action -ne 'reset-database') { throw '确认输入已结束，取消当前部署／反部署操作。' }
            return $null
        }
        if ($answer -ceq 'YES') { return [pscustomobject]@{ backupRoot = '' } }
        Write-Host '确认未通过，未执行归零。'
    }
}
# 选择归零方式和备份目录。直接归零走独立的精确确认。
function Read-DatabaseResetChoice([switch]$AllowBack) {
    if ([Console]::IsInputRedirected) { throw '数据库归零须在交互终端执行。' }
    try {
        $script:FzfExecutable = Find-InstalledFzf
        $version = Invoke-Capture $script:FzfExecutable @('--version') 8
        if ($version.code -ne 0 -or !$version.text) { throw 'fzf 版本检查失败。' }
    } catch {
        throw '数据库归零需要可用的 fzf。请用 winget install --id junegunn.fzf -e 安装，或设置 JOBS_IM_FZF_BIN。'
    }
    Write-Host "实例：$State"
    Write-Host '清除账号、会话、消息及其他业务表数据，调试服务将停止。'
    Write-Host '同时清除当前用户默认目录中本实例的 CLI 本地 SQLite，包括登录记录和未发送的数据。请先退出 CLI。'
    Write-Host 'PostgreSQL 备份不包含 CLI 本地数据，归零后无法从该备份恢复。'
    Write-Host '保留数据库结构、部署标识、配置、恢复日志、应用文件、既有备份和恢复密钥。旧 JetStream 将隔离保存。'
    $chooseDirectory = $false
    while ($true) {
        if (!$chooseDirectory) {
            $choice = Select-KeyboardChoice @('back|返回','backup|备份后归零（默认）','clear|不备份直接归零') `
                '归零方式 · ↑/↓ 选择，回车确认，← 返回，Esc/Ctrl+C 取消' -KeyboardOnly -AllowBack -InitialPosition 2
            if ($choice -eq 'back') {
                if ($AllowBack) { return 'back' }
                return $null
            }
            if ($choice -eq 'cancel') { return $null }
            if ($choice -eq 'clear') {
                $confirmation = Confirm-DatabaseResetWithoutBackup
                if ($confirmation -eq 'back') { continue }
                return $confirmation
            }
            if ($choice -ne 'backup') { throw 'fzf 选择未完成，未执行归零。' }
            $chooseDirectory = $true
        }

        $desktop = [Environment]::GetFolderPath([Environment+SpecialFolder]::DesktopDirectory, [Environment+SpecialFolderOption]::DoNotVerify)
        Write-Host "系统桌面：$desktop"
        $choice = Select-KeyboardChoice @('desktop|使用系统桌面（默认）','custom|指定其他目录','back|← 返回','cancel|取消') `
            '备份目录 · ↑/↓ 选择，回车确认，← 返回上一层，Esc/Ctrl+C 取消' -KeyboardOnly -AllowBack
        if ($choice -eq 'cancel') { return $null }
        if ($choice -eq 'back') { $chooseDirectory = $false; continue }
        if ($choice -eq 'desktop') {
            $candidate = $desktop
        } elseif ($choice -eq 'custom') {
            $reply = Read-JobsConfigChoice '请输入或拖入绝对目录，空行返回备份目录菜单：' -AllowBack
            if ($reply.Back) { continue }
            $candidate = $reply.Answer
            if ($null -eq $candidate) {
                if ($Action -ne 'reset-database') { throw '目录输入已结束，取消当前部署／反部署操作。' }
                return $null
            }
            if (!$candidate) { continue }
        } else {
            throw 'fzf 选择未完成，未执行归零。'
        }
        if ($candidate -match '^\s*(["''])(.*)\1\s*$') { $candidate = $Matches[2] }
        try {
            if (![IO.Path]::IsPathFullyQualified($candidate)) { throw '路径必须完整。' }
            $folder = Get-Item -LiteralPath $candidate -Force
            if (!$folder.PSIsContainer -or $folder.PSProvider.Name -ne 'FileSystem') { throw '请选择文件目录。' }
            Assert-PlainPath $folder.FullName
            $candidateRoot = Join-Path $folder.FullName ('JobsIM-数据库归零-' + [Guid]::NewGuid().ToString('N'))
            $separator = [IO.Path]::DirectorySeparatorChar
            foreach ($protectedRoot in @($State, $Repo, $Recovery)) {
                if ($candidateRoot.StartsWith($protectedRoot.TrimEnd('\','/') + $separator, [StringComparison]::OrdinalIgnoreCase)) {
                    throw '目录与源码、实例或恢复密钥重合。'
                }
            }
            return [pscustomobject]@{ backupRoot = $candidateRoot }
        } catch {
            Write-Host '请选择既有、可写且位于源码、实例和解密密钥之外的绝对目录。'
        }
    }
}

function Invoke-BusinessDatabaseReset([string]$Role, [string]$Deployment, [int]$Apply) {
    $businessPath = Join-Path $State 'Postgres/business'
    $adminPath = Join-Path $State 'Postgres/business.admin.password'
    Assert-PlainPath $adminPath
    $environment = @{
        PGHOST = '127.0.0.1'
        PGPORT = [string]$script:PgProfile.businessPort
        PGUSER = 'jobsim_admin'
        PGPASSWORD = [IO.File]::ReadAllText($adminPath)
        PGDATABASE = "jobsim_$Role"
        PGCONNECT_TIMEOUT = '5'
    }
    try {
        $sql = Join-Path $Repo '部署/公共组件/数据库数据归零/reset.sql'
        Invoke-Tool (Join-Path $script:PgBin 'psql.exe') @(
            '--no-psqlrc', '--quiet', '--no-password', '--set', 'ON_ERROR_STOP=1',
            '--set', "reset_role=$Role", '--set', "reset_deployment=$Deployment",
            '--set', "reset_data_dir=$businessPath", '--set', 'reset_windows=1',
            '--set', "reset_apply=$Apply", '--file', $sql
        ) $environment
    } finally {
        $environment.Clear()
    }
}
# 只在当前用户有 CLI 目录时复用已安装的原生 Go，由 CLI 核对归属和占用。
function Invoke-LocalCliReset([ValidateSet('check','apply')][string]$Phase, [string]$Deployment) {
    if (![IO.Path]::IsPathFullyQualified($env:APPDATA)) { throw '无法确认当前用户的 APPDATA 目录。' }
    $cliRoot = Join-Path $env:APPDATA 'JobsIM/CLI'
    Assert-PlainPath $cliRoot
    if (!(Test-Path -LiteralPath $cliRoot)) {
        Write-Host '本机没有默认 CLI 数据目录。'
        return
    }
    if (!(Test-Path -LiteralPath $cliRoot -PathType Container)) { throw 'CLI 数据目录类型异常。' }
    $script:ToolArch = switch ([Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()) {
        'X64' { 'amd64' }
        'Arm64' { 'arm64' }
        default { throw '未支持本机原生架构。' }
    }
    $goPath = Find-InstalledHostChatTool 'go' $env:JOBS_IM_GO
    $module = Join-Path $Repo '代码/项目代码/项目代码/CLI'
    $environment = @{
        GOWORK = 'off'
        GOTOOLCHAIN = 'local'
        GOPROXY = 'off'
        GONOPROXY = 'none'
        GOENV = 'off'
        GOFLAGS = ''
        GOOS = 'windows'
        GOARCH = $script:ToolArch
    }
    try {
        $result = Invoke-Tool $goPath @(
            '-C', $module, 'run', '-buildvcs=false', '-mod=readonly', './cmd/jobsim-reset',
            '--phase', $Phase, '--state', $State, '--deployment', $Deployment
        ) $environment -CaptureUtf8
        if ($result) { Write-Host $result.Trim() }
    } catch {
        throw ('请关闭本实例的 CLI，检查本地数据归属和 Go 离线依赖后重试。' + $_.Exception.Message)
    }
}
# 记录实际归零步骤的起止与耗时，保留原操作的返回值和失败。
function Invoke-DatabaseResetStage([string]$Name, [scriptblock]$Operation) {
    $clock = [Diagnostics.Stopwatch]::StartNew()
    Write-Host "归零进度｜$Name｜开始"
    try {
        & $Operation
    } catch {
        Write-Host "归零进度｜$Name｜失败，用时 $(Format-DeploymentElapsed $clock.Elapsed)"
        throw
    }
    Write-Host "归零进度｜$Name｜完成，用时 $(Format-DeploymentElapsed $clock.Elapsed)"
}
# 在确认后按实际归零步骤推进，保留已提交的清理断点。
function Reset-BusinessDatabases([switch]$AllowBack) {
    if ($Yes -or $NoBackup) { throw '归零请在操作菜单内确认，不能使用 -Yes 或 -NoBackup。' }
    $reviewed = Assert-ResetInstance
    $choice = Read-DatabaseResetChoice -AllowBack:$AllowBack
    if ($choice -eq 'back') { return 'back' }
    if (!$choice) { Write-Host '已取消，未执行归零。'; return }

    Invoke-DatabaseResetStage '停止调试服务并锁定实例' {
        Request-HostStop
        Stop-Backend
        Require-Stopped
        Stop-Nats
        Wait-RunFinalization
        Stop-ManagedPg
        Enter-Transaction
    }
    $instance = Invoke-DatabaseResetStage '复核实例标识与归属' {
        $verified = Assert-ResetInstance
        if ($verified.deployment -cne $reviewed.deployment) { throw '实例标识在确认期间变化，未归零。' }
        if ($Action -ne 'reset-database' -and
            (!$verified.origin.sealed -or (Get-SnapshotHash (Get-ResourceSnapshot)) -cne $verified.origin.snapshotHash)) {
            throw '部署原点未封存或资源已变化，未执行归零。'
        }
        $verified
    }
    $script:Origin = $instance.origin
    $script:PgBin = $instance.profile.bin
    Initialize-OwnedConsole

    $rolesToClear = @($Roles | Where-Object { $_ -ne 'journal' })
    $pending = Join-Path $State 'Application/database-reset.pending'
    $isResume = Test-Path -LiteralPath $pending
    Assert-PlainPath $pending
    if ($isResume) {
        if ([IO.File]::ReadAllText($pending) -cne $instance.deployment) { throw '归零断点归属不明，请核对原实例。' }
        Write-Host '继续上次尚未全部完成的数据库归零。'
    }
    Invoke-DatabaseResetStage '预检本机 CLI SQLite' { Invoke-LocalCliReset check $instance.deployment }
    try {
        Invoke-DatabaseResetStage '启动 PostgreSQL 以核验业务库' { Start-ManagedPg }
        for ($index = 0; $index -lt $rolesToClear.Count; $index++) {
            $role = $rolesToClear[$index]
            Invoke-DatabaseResetStage "核验业务库 $($index + 1)/$($rolesToClear.Count) $role" {
                Invoke-BusinessDatabaseReset $role $instance.deployment 0
            }
        }
        if ($choice.backupRoot) {
            Invoke-DatabaseResetStage '创建并验证归零备份' {
                $script:Backups = $choice.backupRoot
                Assert-StatePath
                Find-OperationalTools
                # The verified backup snapshots managed PG while it is stopped.
                Stop-ManagedPg
                try { Backup-Instance } catch { throw ('备份失败，本轮未执行归零。' + $_.Exception.Message) }
            }
            Invoke-DatabaseResetStage '重新启动 PostgreSQL 以清理业务库' { Start-ManagedPg }
        }
        if (!$isResume) {
            $marker = [IO.File]::Open($pending, [IO.FileMode]::CreateNew)
            try {
                $marker.Write([Text.Encoding]::UTF8.GetBytes($instance.deployment))
                $marker.Flush($true)
            } finally {
                $marker.Dispose()
            }
        }
        for ($index = 0; $index -lt $rolesToClear.Count; $index++) {
            $role = $rolesToClear[$index]
            Invoke-DatabaseResetStage "清理业务库 $($index + 1)/$($rolesToClear.Count) $role" {
                try { Invoke-BusinessDatabaseReset $role $instance.deployment 1 }
                catch { throw "域 $role 归零未完成。此前成功的域已提交，正常启动已暂停；可重新运行本入口。" }
            }
        }
        Invoke-DatabaseResetStage '隔离旧 JetStream' {
            try {
                Assert-PlainPath $NatsStore
                if ((Test-Path -LiteralPath $NatsStore) -and
                    (Get-ChildItem -LiteralPath $NatsStore -Force | Select-Object -First 1)) {
                    $retiredStore = Join-Path $State ('Application/RetiredJetStream-' + [Guid]::NewGuid().ToString('N'))
                    [IO.Directory]::Move($NatsStore, $retiredStore)
                    Write-Host "旧 JetStream 已隔离保留：$retiredStore"
                }
                if (Test-Path -LiteralPath $NatsConfig -PathType Leaf) { Protect-Directory $NatsStore }
            } catch {
                throw '业务域已清理，但旧 JetStream 未隔离。正常启动已暂停，可重新运行本入口。'
            }
        }
        Invoke-DatabaseResetStage '清理本机 CLI SQLite' {
            try { Invoke-LocalCliReset apply $instance.deployment }
            catch { throw ('业务域已清理，但 CLI 本地数据归零未完成。已保留断点，请重新运行「数据库数据归零」。' + $_.Exception.Message) }
        }
    } finally {
        Invoke-DatabaseResetStage '停止归零用 PostgreSQL' { Stop-ManagedPg }
    }
    Invoke-DatabaseResetStage '完成归零登记' {
        [IO.File]::Delete($pending)
        Seal-Origin
    }
    $script:ResetCompleted = $true
    if ($Action -eq 'reset-database') {
        Write-Host '业务数据库归零完成。重新使用本机部署入口启动调试服务。'
    } else {
        Write-Host '业务数据库归零完成，继续当前流程。'
    }
}


# 控制台逐键读取，保留整行文本和已有回车语义。
# 等上一页的重复按键和回车排空，再进入新的配置页。
function Clear-JobsConfigPendingInput {
    if ([Console]::IsInputRedirected) { return }
    $maximum = [System.Diagnostics.Stopwatch]::StartNew()
    $idle = [System.Diagnostics.Stopwatch]::StartNew()
    while ($idle.ElapsedMilliseconds -lt 180 -and $maximum.ElapsedMilliseconds -lt 1500) {
        if ([Console]::KeyAvailable) {
            $null = [Console]::ReadKey($true)
            $idle.Restart()
        } else {
            Start-Sleep -Milliseconds 10
        }
    }
    if ($idle.ElapsedMilliseconds -lt 180) { throw [OperationCanceledException]::new('切换配置页时终端仍持续收到按键，本轮配置已取消。') }
}

function Read-JobsConfigChoice([string]$Prompt, [switch]$AllowBack, [switch]$PromptOnOwnLine, [switch]$HideBackHint) {
    if (!$AllowBack -or [Console]::IsInputRedirected) {
        Write-JobsEnterChoiceText -NoNewline:(!$PromptOnOwnLine) $Prompt
        return @{ Back = $false; Answer = [Console]::ReadLine() }
    }
    if (!$HideBackHint) { $Prompt += '（← 回到上一页配置）' }
    if ($Prompt) { Write-JobsEnterChoiceText -NoNewline:(!$PromptOnOwnLine) $Prompt }
    $answer = [Text.StringBuilder]::new()
    while ($true) {
        $key = [Console]::ReadKey($true)
        switch ($key.Key) {
            LeftArrow {
                Clear-JobsConfigPendingInput
                Write-Host ''
                return @{ Back = $true; Answer = $null }
            }
            Enter { Write-Host ''; return @{ Back = $false; Answer = $answer.ToString() } }
            Backspace {
                if ($answer.Length -gt 0) {
                    $answer.Length--
                    [Console]::Write("`b `b")
                }
            }
            Escape { Write-Host ''; return @{ Back = $false; Answer = $null } }
            default {
                if (![char]::IsControl($key.KeyChar)) {
                    [void]$answer.Append($key.KeyChar)
                    [Console]::Write($key.KeyChar)
                }
            }
        }
    }
}

# 按部署方向解释完整输入行，并恢复调用方的备份位置及锁所有权。
function Invoke-OptionalDatabaseReset([string]$Flow, [switch]$AllowBack) {
    $script:ResetCompleted = $false
    if ($Yes -or [Console]::IsInputRedirected) {
        Write-Host '数据库归零：无人值守或输入已重定向，未询问，保留现有数据。'
        return
    }
    if (!(Test-Path -LiteralPath (Join-Path $State 'Application/instance.json') -PathType Leaf)) {
        Write-Host '数据库归零：没有现有实例，无需归零。'
        return
    }
    if ($Mode -eq 'server' -or
        !(Test-Path -LiteralPath (Join-Path $State 'origin.json') -PathType Leaf) -or
        !(Test-Path -LiteralPath (Join-Path $State 'Postgres/journal.connection-profile.json') -PathType Leaf) -or
        (Read-Origin).mode -cne 'local') {
        Write-Host '数据库归零：当前实例不符合受管调试归零条件，未询问，保留现有数据。'
        return
    }
    $prompt = if ($Flow -eq 'deploy') {
        '是否保留PostgreSQL里的生产数据？（回车 = 保留；任意字符 + 回车 = 归零）'
    } else {
        '是否保留PostgreSQL里的生产数据？（回车 = 进入归零菜单；任意字符 + 回车 = 保留）'
    }
    while ($true) {
        if ($AllowBack) { Clear-JobsConfigPendingInput }
        $inputChoice = Read-JobsConfigChoice $prompt -AllowBack:$AllowBack -PromptOnOwnLine -HideBackHint
        if ($inputChoice.Back) { return 'back' }
        $answer = $inputChoice.Answer
        if ($null -eq $answer) { throw '输入已结束，取消当前部署／反部署操作。' }
        if (($Flow -eq 'deploy' -and $answer -ceq '') -or ($Flow -eq 'undeploy' -and $answer -cne '')) {
            $selection = if ($Flow -eq 'deploy') { '收到空行' } else { '收到非空输入' }
            Write-Host "数据库归零：${selection}，保留现有数据。"
            return
        }
        Write-Host '数据库归零：已进入归零方式选择。'
        $originalBackups = $Backups
        try {
            $resetResult = Reset-BusinessDatabases -AllowBack:$AllowBack
            if ($resetResult -notcontains 'back') { return }
        } finally {
            $script:Backups = $originalBackups
            if (!$script:ResetCompleted -and $script:Lock) {
                $script:Lock.Dispose()
                $script:Lock = $null
            }
        }
    }
}
