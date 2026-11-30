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

# 选择归零方式和备份目录。直接归零走独立的精确确认。
function Read-DatabaseResetChoice {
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
    Write-Host '保留数据库结构、部署标识、配置、恢复日志、应用文件、既有备份和恢复密钥。旧 JetStream 将隔离保存。'
    $chooseDirectory = $false
    while ($true) {
        if (!$chooseDirectory) {
            $choice = Select-KeyboardChoice @('backup|备份后归零（默认）','clear|不备份直接归零','cancel|取消') `
                '归零方式 · ↑/↓ 选择，回车确认，Esc/Ctrl+C 取消' -KeyboardOnly
            if ($choice -eq 'cancel') { return $null }
            if ($choice -eq 'clear') {
                while ($true) {
                    Write-JobsEnterChoiceText -NoNewline '输入大写 YES 确认不备份直接归零：'
                    $answer = [Console]::ReadLine()
                    if ($null -eq $answer) {
                        if ($Action -ne 'reset-database') { throw '确认输入已结束，取消当前部署／反部署操作。' }
                        return $null
                    }
                    if ($answer -ceq 'YES') { return [pscustomobject]@{ backupRoot = '' } }
                    $choice = Select-KeyboardChoice @('cancel|取消（默认）','retry|重新确认不备份归零') `
                        '确认未通过 · ↑/↓ 选择，回车确认，← 返回上一层，Esc/Ctrl+C 取消' -KeyboardOnly -AllowBack
                    if ($choice -eq 'cancel') { return $null }
                    if ($choice -eq 'back') { break }
                    if ($choice -ne 'retry') { throw 'fzf 选择未完成，未执行归零。' }
                }
                continue
            }
            if ($choice -ne 'backup') { throw 'fzf 选择未完成，未执行归零。' }
            $chooseDirectory = $true
        }

        $desktop = [Environment]::GetFolderPath([Environment+SpecialFolder]::DesktopDirectory, [Environment+SpecialFolderOption]::DoNotVerify)
        Write-Host "系统桌面：$desktop"
        $choice = Select-KeyboardChoice @('desktop|使用系统桌面（默认）','custom|指定其他目录','cancel|取消') `
            '备份目录 · ↑/↓ 选择，回车确认，← 返回上一层，Esc/Ctrl+C 取消' -KeyboardOnly -AllowBack
        if ($choice -eq 'cancel') { return $null }
        if ($choice -eq 'back') { $chooseDirectory = $false; continue }
        if ($choice -eq 'desktop') {
            $candidate = $desktop
        } elseif ($choice -eq 'custom') {
            Write-JobsEnterChoiceText -NoNewline '请输入或拖入绝对目录，空行返回备份目录菜单：'
            $candidate = [Console]::ReadLine()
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

function Reset-BusinessDatabases {
    if ($Yes -or $NoBackup) { throw '归零请在操作菜单内确认，不能使用 -Yes 或 -NoBackup。' }
    $reviewed = Assert-ResetInstance
    $choice = Read-DatabaseResetChoice
    if (!$choice) { Write-Host '已取消，未执行归零。'; return }

    Request-HostStop
    Stop-Backend
    Require-Stopped
    Stop-Nats
    Wait-RunFinalization
    Stop-ManagedPg
    Enter-Transaction
    $instance = Assert-ResetInstance
    if ($instance.deployment -cne $reviewed.deployment) { throw '实例标识在确认期间变化，未归零。' }
    if ($Action -ne 'reset-database' -and
        (!$instance.origin.sealed -or (Get-SnapshotHash (Get-ResourceSnapshot)) -cne $instance.origin.snapshotHash)) {
        throw '部署原点未封存或资源已变化，未执行归零。'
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
    try {
        Start-ManagedPg
        foreach ($role in $rolesToClear) { Invoke-BusinessDatabaseReset $role $instance.deployment 0 }
        if ($choice.backupRoot) {
            $script:Backups = $choice.backupRoot
            Assert-StatePath
            Find-OperationalTools
            # The verified backup snapshots managed PG while it is stopped.
            Stop-ManagedPg
            try { Backup-Instance } catch { throw ('备份失败，本轮未执行归零。' + $_.Exception.Message) }
            Start-ManagedPg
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
        foreach ($role in $rolesToClear) {
            try { Invoke-BusinessDatabaseReset $role $instance.deployment 1 }
            catch { throw "域 $role 归零未完成。此前成功的域已提交，正常启动已暂停；可重新运行本入口。" }
            Write-Host "已归零：$role"
        }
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
    } finally {
        Stop-ManagedPg
    }
    [IO.File]::Delete($pending)
    Seal-Origin
    $script:ResetCompleted = $true
    if ($Action -eq 'reset-database') {
        Write-Host '业务数据库归零完成。重新使用本机部署入口启动调试服务。'
    } else {
        Write-Host '业务数据库归零完成，继续当前流程。'
    }
}

# 按部署方向解释完整输入行，并恢复调用方的备份位置及锁所有权。
function Invoke-OptionalDatabaseReset([string]$Flow) {
    $script:ResetCompleted = $false
    if ($Yes -or [Console]::IsInputRedirected -or
        !(Test-Path -LiteralPath (Join-Path $State 'Application/instance.json') -PathType Leaf)) { return }
    if ($Mode -eq 'server' -or
        !(Test-Path -LiteralPath (Join-Path $State 'origin.json') -PathType Leaf) -or
        !(Test-Path -LiteralPath (Join-Path $State 'Postgres/journal.connection-profile.json') -PathType Leaf) -or
        (Read-Origin).mode -cne 'local') { return }
    if ($Flow -eq 'deploy') {
        Write-JobsEnterChoiceText -NoNewline '部署前是否归零本机调试数据库？回车跳过，输入任意字符后回车进入归零：'
    } else {
        Write-JobsEnterChoiceText -NoNewline '反部署前是否归零本机调试数据库？回车进入归零，输入任意字符后回车跳过：'
    }
    $answer = [Console]::ReadLine()
    if ($null -eq $answer) { throw '输入已结束，取消当前部署／反部署操作。' }
    if (($Flow -eq 'deploy' -and $answer -ceq '') -or ($Flow -eq 'undeploy' -and $answer -cne '')) {
        Write-Host '已跳过数据库归零。'
        return
    }
    $originalBackups = $Backups
    try {
        Reset-BusinessDatabases
    } finally {
        $script:Backups = $originalBackups
        if (!$script:ResetCompleted -and $script:Lock) {
            $script:Lock.Dispose()
            $script:Lock = $null
        }
    }
}
