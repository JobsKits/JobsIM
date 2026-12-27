#requires -Version 7.4
# Created by Jobs on 2026年11月14日，星期六.
[CmdletBinding()]
param(
    [ValidateSet('check','plan','status','run','host-run','stop','backup','reset-database','undeploy','help')][string]$Action = 'run',
    [string]$State = $env:JOBS_IM_DEPLOY_STATE,
    [switch]$Yes,
    [switch]$NoBackup,
    [ValidateSet('local','server')][string]$Mode = '',
    [switch]$Check,
    [switch]$Plan
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$ExplicitState = ![string]::IsNullOrWhiteSpace($State)
$HostChatPathSupplied = $PSBoundParameters.ContainsKey('State') -and $ExplicitState -and [IO.Path]::IsPathFullyQualified($State)
$HostChatPortLayout = $null
$HostChatReadyIdentity = $null
$HostChatCleaningUp = $false
$PgBin = ''
$PgProfile = $null
$DatabaseURLs = @{}
$DatabaseRoute = ''
$CreatingPg = $false
$RunId = [Guid]::NewGuid().ToString('N')
$ExitStatus = 0
$Origin = $null
$DataChoice = ''
$FzfExecutable = ''
$ResetCompleted = $false
$QrBinary = ''
$QrPage = ''
$VerifiedQuickQROrigin = ''
$VerifiedLanQROrigin = ''
$Cloudflared = ''
$AccessMode = 'loopback'
$NgrokCaRequested = $false
$LanHandoffDirectory = ''
$DeploymentProgress = $null
$LanTLSDirectory = ''
$BackendArguments = @()
$BackendEnvironment = @{}
$ExpectedDeploymentId = ''
$CaFingerprint = ''
$RecoveringTunnel = $false
$ActiveBackend = $null
$TunnelProcess = $null
$DeploymentResultValues = [ordered]@{}
$DeploymentResultPrinted = $false
$DebugAdminCredentialsOrigin = ''
$DeferDeploymentResults = $false
$ProductionAdminSetup = $null
$Repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../..'))
$RepoId = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($Repo))).Substring(0,16).ToLowerInvariant()
$DefaultLocalState = [IO.Path]::GetFullPath((Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) "JobsIM/Instances/$RepoId/local"))
if (!$State) { $State = $DefaultLocalState }
$State = [IO.Path]::GetFullPath($State)
$Parent = Split-Path $State -Parent
$Backups = if ($env:JOBS_IM_BACKUP_DIR) { [IO.Path]::GetFullPath($env:JOBS_IM_BACKUP_DIR) } else { Join-Path $Parent "Backups/$(Split-Path $State -Leaf)" }
$Recovery = if ($env:JOBS_IM_RECOVERY_DIR) { [IO.Path]::GetFullPath($env:JOBS_IM_RECOVERY_DIR) } else { Join-Path $Parent "RecoveryKeys/$(Split-Path $State -Leaf)" }
$HttpsPort = if ($env:JOBS_IM_HTTPS_PORT) { [int]$env:JOBS_IM_HTTPS_PORT } else { 9443 }
$RolePort = if ($env:JOBS_IM_INTERNAL_PORT) { [int]$env:JOBS_IM_INTERNAL_PORT } else { 18101 }
$NatsPort = if ($env:JOBS_IM_NATS_PORT) { [int]$env:JOBS_IM_NATS_PORT } else { 4222 }
$NatsMaxFile = if ($env:JOBS_IM_NATS_MAX_FILE_BYTES) { [long]$env:JOBS_IM_NATS_MAX_FILE_BYTES } else { 536870912 }
$NatsMaxMemory = if ($env:JOBS_IM_NATS_MAX_MEMORY_BYTES) { [long]$env:JOBS_IM_NATS_MAX_MEMORY_BYTES } else { 33554432 }
$NatsConfig = Join-Path $State 'Secrets/nats.conf'
$NatsStore = Join-Path $State 'Application/JetStream'
$NatsTokenFile = if ($env:JOBS_IM_NATS_TOKEN_FILE) { [IO.Path]::GetFullPath($env:JOBS_IM_NATS_TOKEN_FILE) } else { Join-Path $State 'Secrets/nats.token' }
$NatsUrl = if ($env:JOBS_IM_NATS_URL) { $env:JOBS_IM_NATS_URL } else { "nats://127.0.0.1:$NatsPort" }
$roleSource=Get-Content -LiteralPath (Join-Path $Repo '代码/项目代码/后端/Go/cmd/jobsimd/main.go') -Raw
$roleMatch=[regex]::Match($roleSource,'(?m)^\s*roles := \[\]string\{([^}]+)\}')
if (!$roleMatch.Success) { throw '无法读取当前Go角色顺序；不猜测端口。' }
$Services=@([regex]::Matches($roleMatch.Groups[1].Value,'"([a-z_]+)"')|ForEach-Object{$_.Groups[1].Value})
if ('sync' -notin $Services -or 'journal' -notin $Services) { throw '当前源码缺sync/journal角色。' }
$Roles=@($Services|Where-Object{$_ -ne 'governance'})
$RoleLast=$RolePort+$Services.Count-1
$NatsProcess=$null
$Lock = $null
# Keep control sequences out of redirected output and PowerShell information records.
function Test-JobsEnterChoiceColor {
    if ($null -ne [Environment]::GetEnvironmentVariable('NO_COLOR', 'Process') -or
        $env:TERM -ieq 'dumb' -or
        ($env:OS -ne 'Windows_NT' -and -not $env:TERM) -or
        $env:PLAIN_OUTPUT -eq '1' -or $env:IS_SOURCETREE_RUNTIME -eq '1') { return $false }
    if ($Host.Name -cne 'ConsoleHost' -or [Console]::IsInputRedirected -or [Console]::IsOutputRedirected) {
        return $false
    }
    foreach ($name in [Environment]::GetEnvironmentVariables('Process').Keys) {
        if ($name -match '^(SOURCETREE|SOURCE_TREE)') { return $false }
    }
    return $true
}

function Write-JobsEnterChoiceText {
    param([Parameter(Position=0)][string]$Text, [switch]$NoNewline)
    if (-not (Test-JobsEnterChoiceColor)) {
        if ($Host.Name -ne 'ConsoleHost') {
            Write-Host $Text -NoNewline:$NoNewline
        } elseif ($NoNewline) {
            [Console]::Write($Text)
        } else {
            [Console]::WriteLine($Text)
        }
        return
    }
    $capability = $Host.UI.PSObject.Properties['SupportsVirtualTerminal']
    if ($null -ne $capability -and [bool]$capability.Value) {
        $escape = [string][char]27
        [Console]::Write($escape + '[1;31m' + $Text + $escape + '[0m')
        if (-not $NoNewline) { [Console]::WriteLine() }
    } else {
        Write-Host $Text -ForegroundColor Red -NoNewline:$NoNewline
    }
}

# 只为交互终端着色，PowerShell Transcript 保留纯文本。
function Write-DeploymentUrls([string]$Text,[string]$Style = '') {
    if (-not (Test-JobsEnterChoiceColor)) {
        if ($Host.Name -eq 'ConsoleHost' -and $Text -match '退出码') { [Console]::WriteLine($Text) }
        else { Write-Host $Text }
        return
    }
    $hostStyle = @{}
    switch ($Style) {
        '32' { $hostStyle.ForegroundColor = 'DarkGreen' }
        '36' { $hostStyle.ForegroundColor = 'DarkCyan' }
        '1;31' { $hostStyle.ForegroundColor = 'Red' }
    }
    $capability = $Host.UI.PSObject.Properties['SupportsVirtualTerminal']
    if ($null -eq $capability -or -not [bool]$capability.Value) {
        Write-Host $Text @hostStyle
        return
    }
    $escape = [string][char]27
    $reset = $escape + '[0m'
    $baseStyle = if ($Style) { $escape + '[' + $Style + 'm' } else { '' }
    $offset = 0
    $hasUrls = $false
    $styled = [Text.StringBuilder]::new($baseStyle)
    foreach ($match in [regex]::Matches($Text, '[A-Za-z][A-Za-z0-9+.-]*://[^\s<>"''，。；：！？、（）【】《》「」『』“”‘’]+')) {
        $url = $match.Value
        while ($url.Length) {
            $last = $url[$url.Length-1]
            $open = switch ($last) { ')' { '(' } ']' { '[' } '}' { '{' } default { $null } }
            if ('.,;:!?'.Contains([string]$last) -or
                ($open -and [regex]::Matches($url,[regex]::Escape([string]$last)).Count -gt [regex]::Matches($url,[regex]::Escape($open)).Count)) {
                $url = $url.Substring(0,$url.Length-1)
            } else { break }
        }
        $hasUrls = $true
        $prefix = $Text.Substring($offset,$match.Index-$offset)
        if ($PSVersionTable.PSVersion.Major -ge 7) {
            $null = $styled.Append($prefix).Append($escape + '[32;4m').Append($url).Append($reset).Append($baseStyle)
        } else {
            # 5.1 的 Host 会实际设置色值，逐段保留 Transcript 的纯文本。
            if ($prefix) { Write-Host $prefix -NoNewline @hostStyle }
            [Console]::Write($escape + '[32;4m')
            try { Write-Host $url -ForegroundColor DarkGreen -NoNewline }
            finally { [Console]::Write($reset) }
        }
        $offset = $match.Index + $url.Length
    }
    if ((-not $hasUrls -and -not $Style) -or $PSVersionTable.PSVersion.Major -lt 7) {
        Write-Host $Text.Substring($offset) @hostStyle
        return
    }
    $null = $styled.Append($Text.Substring($offset)).Append($reset)
    $rendering = $PSStyle.OutputRendering
    try {
        $PSStyle.OutputRendering = 'Ansi'
        Write-Host $styled.ToString()
    } finally {
        $PSStyle.OutputRendering = $rendering
    }
}
# Read-Host retains its original input mode, cancellation and result type.
function Read-JobsEnterChoiceHost {
    [CmdletBinding()]
    param([Parameter(Position=0)][string]$Prompt, [switch]$AsSecureString, [switch]$MaskInput)
    if ($Host.Name -ne 'ConsoleHost' -or -not $Prompt) {
        return (Read-Host @PSBoundParameters)
    }
    Write-JobsEnterChoiceText ($Prompt + ': ') -NoNewline
    $null = $PSBoundParameters.Remove('Prompt')
    return (Read-Host @PSBoundParameters)
}

# Record the round total and enable native row updates only in a compatible Windows console.
function Start-DeploymentProgress {
    $console = $null
    if ($IsWindows -and (Test-JobsEnterChoiceColor)) {
        try { $console = $Host.UI.RawUI } catch { }
    }
    $script:DeploymentProgress = @{
        Clock = [Diagnostics.Stopwatch]::StartNew()
        Phase = ''
        PhaseStart = [TimeSpan]::Zero
        Console = $console
        LastTick = 0L
        Frame = 0
        Anchor = ''
        BufferSize = $null
        WindowSize = $null
        Row = -1
        Columns = 0
    }
    Set-DeploymentPhase '准备部署工具'
}
# Announce a new stage and retain the elapsed result for the stage that just completed.
function Set-DeploymentPhase([string]$Phase) {
    $progress = $script:DeploymentProgress
    if ($progress.Phase) { Write-DeploymentPhaseResult '完成' }
    $progress.Phase = $Phase
    $progress.PhaseStart = $progress.Clock.Elapsed
    $progress.LastTick = 0L
    $progress.Frame = 0
    Write-Host ('部署阶段｜{0}｜开始' -f $Phase)
}
# Format the total hours without wrapping after a day.
function Format-DeploymentElapsed([TimeSpan]$Elapsed) {
    return '{0:00}:{1:00}:{2:00}' -f [long][math]::Floor($Elapsed.TotalHours), $Elapsed.Minutes, $Elapsed.Seconds
}
# Read the reserved console row only while its exact phase text and clock still match.
function Read-DeploymentProgressLine($Progress) {
    $ui = $Progress.Console
    if ($ui.BufferSize -ne $Progress.BufferSize -or $ui.WindowSize -ne $Progress.WindowSize) { return }
    $row = $Progress.Row
    if ($row -ge $ui.CursorPosition.Y) { return }
    $area = [Management.Automation.Host.Rectangle]::new(0,$row,$Progress.Columns-1,$row)
    $cells = $ui.GetBufferContents($area)
    $text = -join $(foreach ($cell in $cells) {
        if ($cell.BufferCellType -ne [Management.Automation.Host.BufferCellType]::Trailing) { $cell.Character }
    })
    if ($text.TrimEnd() -ceq $Progress.Anchor) { return ,$cells }
}
# Reserve one row above the log cursor, then update only the clock and spinner cells.
function Update-DeploymentProgress {
    $progress = $script:DeploymentProgress
    if (!$progress -or !$progress.Console) { return }
    $elapsed = $progress.Clock.Elapsed - $progress.PhaseStart
    $tick = [long][math]::Floor($elapsed.TotalMilliseconds / 200)
    if ($tick -le $progress.LastTick) { return }
    $progress.LastTick = $tick
    $spin = '|/-\'[$progress.Frame]
    $progress.Frame = ($progress.Frame + 1) % 4
    $clock = (Format-DeploymentElapsed $elapsed).PadLeft(12)
    $prefix = "[$clock] "
    $description = "部署进行中｜$($progress.Phase)"
    $line = "$prefix$description $spin"
    $ui = $progress.Console
    try {
        if (!$progress.Anchor) {
            $cursor = $ui.CursorPosition
            $progress.BufferSize = $ui.BufferSize
            $progress.WindowSize = $ui.WindowSize
            $progress.Columns = $ui.LengthInBufferCells($line)
            if ($cursor.X -ne 0) { return }
            if ($progress.Columns -ge $progress.WindowSize.Width -or $progress.WindowSize.Height -lt 2) {
                $progress.Console = $null
                return
            }
            $progress.Row = [math]::Min($cursor.Y,$progress.BufferSize.Height-2)
            $probe = [Management.Automation.Host.Rectangle]::new(0,$cursor.Y,0,$cursor.Y)
            $null = $ui.GetBufferContents($probe)
            Write-DeploymentProgressLine $line
            $progress.Anchor = $line
            if (!(Read-DeploymentProgressLine $progress)) { $progress.Console = $null }
            return
        }
        $existing = Read-DeploymentProgressLine $progress
        if (!$existing) { $progress.Console = $null; return }
        $digits = [Management.Automation.Host.BufferCell[,]]::new(1,$clock.Length)
        for ($index=0; $index -lt $clock.Length; $index++) {
            $cell = $existing[0,($index+1)]
            $cell.Character = $clock[$index]
            $digits[0,$index] = $cell
        }
        $tail = [Management.Automation.Host.BufferCell[,]]::new(1,1)
        $last = $progress.Columns-1
        $cell = $existing[0,$last]
        $cell.Character = $spin
        $tail[0,0] = $cell
        $ui.SetBufferContents([Management.Automation.Host.Coordinates]::new(1,$progress.Row),$digits)
        $ui.SetBufferContents([Management.Automation.Host.Coordinates]::new($last,$progress.Row),$tail)
        $progress.Anchor = $line
    } catch { $progress.Console = $null }
}
# Use stdout directly for the one reserved line so transient frames stay out of PowerShell streams.
function Write-DeploymentProgressLine([string]$Line) {
    [Console]::WriteLine($Line)
}
# Erase only the owned timer row, leaving the active log cursor and real output intact.
function Clear-DeploymentProgress {
    $progress = $script:DeploymentProgress
    if (!$progress -or !$progress.Console -or !$progress.Anchor) { return }
    try {
        $existing = Read-DeploymentProgressLine $progress
        if (!$existing) { $progress.Console = $null; return }
        $cell = $existing[0,0]
        $cell.Character = ' '
        $area = [Management.Automation.Host.Rectangle]::new(0,$progress.Row,$Progress.Columns-1,$progress.Row)
        $progress.Console.SetBufferContents($area,$cell)
    } catch { $progress.Console = $null }
    finally { $progress.Anchor = '' }
}
# Clear the dynamic line before recording the stage outcome and its elapsed time.
function Write-DeploymentPhaseResult([string]$Result) {
    Clear-DeploymentProgress
    $progress = $script:DeploymentProgress
    $elapsed = $progress.Clock.Elapsed - $progress.PhaseStart
    Write-Host ('部署阶段｜{0}｜{1}，用时 {2}' -f $progress.Phase, $Result, (Format-DeploymentElapsed $elapsed))
}
# Print the final stage outcome and total for the deploy round.
function Complete-DeploymentProgress([string]$Result) {
    $progress = $script:DeploymentProgress
    $progress.Clock.Stop()
    $stageResult = if ($Result -eq '部署就绪') { '完成' } else { $Result }
    Write-DeploymentPhaseResult $stageResult
    $script:DeploymentProgress = $null
    Write-Host ('{0}｜总耗时 {1}' -f $Result, (Format-DeploymentElapsed $progress.Clock.Elapsed))
}
# Preserve the original process deadline while giving long captured probes a chance to redraw.
function Wait-DeploymentProcess([Diagnostics.Process]$Process,[int]$Milliseconds) {
    if (!$script:DeploymentProgress -or !$script:DeploymentProgress.Console) { return $Process.WaitForExit($Milliseconds) }
    $deadline = [Diagnostics.Stopwatch]::StartNew()
    do {
        $remaining = [int][math]::Max(0, $Milliseconds - $deadline.ElapsedMilliseconds)
        if ($Process.WaitForExit([math]::Min(200, $remaining))) { return $true }
        if ($deadline.ElapsedMilliseconds -ge $Milliseconds) { return $false }
        Update-DeploymentProgress
    } while ($true)
}
# Use the same progress row while waiting to retry a transient tool request.
function Wait-DeploymentRetry([int]$Seconds, [int]$Milliseconds=($Seconds*1000)) {
    if (!$script:DeploymentProgress -or !$script:DeploymentProgress.Console) {
        Start-Sleep -Milliseconds $Milliseconds
        return
    }
    $clock = [Diagnostics.Stopwatch]::StartNew()
    while (($remaining = $Milliseconds - $clock.ElapsedMilliseconds) -gt 0) {
        Start-Sleep -Milliseconds ([math]::Min(200L, $remaining))
        Update-DeploymentProgress
    }
}
function Assert-StatePath {
    $root = [IO.Path]::GetPathRoot($State)
    if ($State.TrimEnd('\','/') -eq $root.TrimEnd('\','/') -or $State -eq $HOME) { throw 'state必须是独立目录。' }
    foreach ($path in @($State,$Backups,$Recovery)) {
        Assert-PlainPath $path
        if ($path -eq $Repo -or $path.StartsWith($Repo.TrimEnd('\','/')+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) { throw '实例、归档与解密私钥必须位于源码之外。' }
        if ((Test-Path -LiteralPath $path) -and ((Get-Item -LiteralPath $path).Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw '不接管符号链接或junction目录。' }
    }
    foreach ($path in @($Backups,$Recovery)) {
        if ($path -eq $State -or $path.StartsWith($State.TrimEnd('\','/')+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) { throw '备份与恢复私钥必须位于state之外。' }
    }
    if ($Recovery -eq $Backups -or $Recovery.StartsWith($Backups.TrimEnd('\','/')+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase) -or $Backups.StartsWith($Recovery.TrimEnd('\','/')+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) { throw '加密归档和解密私钥不能在同一目录树中。' }
    if ($HttpsPort -le 1024 -or $HttpsPort -gt 65535 -or $RolePort -le 1024 -or $RoleLast -gt 65535 -or $NatsPort -le 1024 -or $NatsPort -gt 65535) { throw '动态角色及NATS端口须在1025～65535。' }
    if ($NatsMaxFile -lt 536870912 -or $NatsMaxMemory -lt 33554432) { throw 'NATS磁盘下限512MiB、内存下限32MiB，可显式调大。' }
    if ($NatsUrl -cne "nats://127.0.0.1:$NatsPort" -or (Split-Path $NatsTokenFile -Parent) -ne (Join-Path $State 'Secrets')) { throw '本入口仅管理loopback NATS，token须在本实例Secrets内。' }
}
function Assert-Owner {
    if($Action -eq 'undeploy' -and (Test-Path -LiteralPath (Join-Path $State 'origin.json'))){$null=Read-Origin;return}
    $owner = Join-Path $State 'owner.json'
    if (Test-Path -LiteralPath $owner) {
        $record = Get-Content -LiteralPath $owner -Raw | ConvertFrom-Json
        if ($record.project -ne $Repo -or $record.user -ne (Get-CurrentOwnerSID)) { throw '收据不属于本项目或当前用户，拒绝接管。' }
    } elseif ((Test-Path -LiteralPath $State) -and @(Get-ChildItem -LiteralPath $State -Force).Count -gt 0) { throw '非空state无归属收据，拒绝接管。' }
}
# 复用文件对象身份和当前用户 SID，检查凭据只容许可信主体读取。
function Get-HostChatPrivateFileIdentity([string]$Path,[long]$Limit) {
    Assert-PlainPath $Path
    $file = Get-Item -LiteralPath $Path -Force
    if ($file.PSIsContainer -or $file.Length -gt $Limit) { throw '宿主调试收据须为有界普通文件。' }
    $identity = Get-ResourceIdentity $Path
    if ($identity.ownerSid -cne (Get-CurrentOwnerSID) -or $identity.links -ne 1) {
        throw '宿主调试收据的文件对象或用户归属不匹配。'
    }
    $acl = Get-Acl -LiteralPath $Path
    $rules = $acl.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])
    $allowed = @($identity.ownerSid, 'S-1-5-18', 'S-1-5-32-544')
    if (!$rules.Count -or @($rules | Where-Object {
        $_.AccessControlType -eq 'Allow' -and $_.IdentityReference.Value -notin $allowed
    }).Count) { throw '宿主调试收据 ACL 允许额外主体访问。' }
    return $identity
}

function Get-HostChatPortOverrides {
    $inputs = @{ https=$env:JOBS_IM_HTTPS_PORT; business=$env:JOBS_IM_BUSINESS_PG_PORT; journal=$env:JOBS_IM_JOURNAL_PG_PORT; broker=$env:JOBS_IM_NATS_PORT; roles=$env:JOBS_IM_INTERNAL_PORT }
    foreach ($alias in @(@('business',$env:JOBS_IM_PG_PORT),@('journal',$env:JOBS_IM_JOURNAL_PORT))) {
        if (!$alias[1]) { continue }
        if ($inputs[$alias[0]] -and $inputs[$alias[0]] -cne $alias[1]) { throw '宿主调试 PostgreSQL 端口参数冲突。' }
        $inputs[$alias[0]] = $alias[1]
    }
    $values = @{}
    foreach ($key in $inputs.Keys) {
        if (!$inputs[$key]) { continue }
        if ($inputs[$key] -cnotmatch '^[1-9][0-9]{0,4}$') { throw '宿主调试端口必须是十进制整数。' }
        $values[$key] = [int]$inputs[$key]
    }
    return $values
}
function Get-HostChatPorts($Layout) {
    if ($Layout.schema -ne 1 -or ($Layout.roles -isnot [int] -and $Layout.roles -isnot [long]) -or
        $Layout.roles -lt 1025 -or $Layout.roles + $Services.Count -gt 65536) {
        throw '宿主调试角色端口范围无效。'
    }
    $ports = @($Layout.https, $Layout.business, $Layout.journal, $Layout.broker) + @($Layout.roles..($Layout.roles+$Services.Count-1))
    if (@($ports | Where-Object { $_ -isnot [long] -and $_ -isnot [int] -or $_ -lt 1025 -or $_ -gt 65535 }).Count -or
        @($ports | Select-Object -Unique).Count -ne $ports.Count) { throw '宿主调试端口重复或越界。' }
    return $ports
}
function New-HostChatPortLayout([hashtable]$Overrides) {
    $offsets = [ordered]@{https=0;business=1;journal=2;broker=3;roles=4}
    $occupied = [Collections.Generic.HashSet[int]]::new()
    foreach ($listener in [Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners()) {
        $null = $occupied.Add($listener.Port)
    }
    foreach ($port in $Overrides.Values) {
        if ($port -lt 1025 -or $port -gt 65535 -or $occupied.Contains($port)) { throw '指定的宿主调试端口不可用。' }
    }
    if (($Overrides.ContainsKey('roles') -and $Overrides.roles+$Services.Count -gt 65536) -or
        @($Overrides.Values | Select-Object -Unique).Count -ne $Overrides.Count) { throw '指定的宿主调试端口重叠或越界。' }
    for ($attempt=0; $attempt -lt 128; $attempt++) {
        $base = [Security.Cryptography.RandomNumberGenerator]::GetInt32(20000, 38000)
        $layout = @{schema=1}
        foreach ($key in $offsets.Keys) {
            $layout[$key] = if ($Overrides.ContainsKey($key)) { $Overrides[$key] } else { $base+$offsets[$key] }
        }
        try { $ports = @(Get-HostChatPorts $layout) } catch { continue }
        if (!@($ports | Where-Object { $occupied.Contains($_) }).Count) { return $layout }
    }
    throw '未找到宿主调试可用端口布局。'
}
# 所有动作复用原实例登记的端口，停止及反部署也按原归属定位。
function Initialize-HostChatState([switch]$ForRun) {
    $marker = Join-Path $State 'host-chat-debug-owner'
    $receipt = Join-Path $State 'host-chat-ports.json'
    Assert-PlainPath $marker
    Assert-PlainPath $receipt
    $marked = Test-Path -LiteralPath $marker
    $recorded = Test-Path -LiteralPath $receipt
    if (!$ForRun -and !$marked -and !$recorded) { return }
    if ($Action -eq 'run') { throw '本目录属于宿主调试实例，请使用 host-run。' }
    $overrides = Get-HostChatPortOverrides
    if ($marked -or $recorded) {
        Assert-Owner
        if (!$marked -or !$recorded) { throw '宿主调试归属或端口收据不完整，保留原实例。' }
        $null = Get-HostChatPrivateFileIdentity $marker 100
        $null = Get-HostChatPrivateFileIdentity $receipt 4096
        if ([IO.File]::ReadAllText($marker) -cne "jobsim-host-chat-debug-v1`n") { throw '宿主调试归属标记无效。' }
        $layout = [IO.File]::ReadAllText($receipt) | ConvertFrom-Json -AsHashtable
        $null = Get-HostChatPorts $layout
        foreach ($name in $overrides.Keys) {
            if ($layout[$name] -ne $overrides[$name]) { throw '指定的端口与宿主调试实例原收据不一致。' }
        }
    } else {
        Assert-Owner
        if (Test-Path -LiteralPath (Join-Path $State 'owner.json')) { throw '普通 JobsIM 实例没有宿主调试归属，未接管。' }
        $layout = New-HostChatPortLayout $overrides
    }
    $script:HostChatPortLayout = $layout
    $script:HttpsPort = $layout.https
    $script:RolePort = $layout.roles
    $script:RoleLast = $RolePort+$Services.Count-1
    $script:NatsPort = $layout.broker
    $script:NatsUrl = "nats://127.0.0.1:$NatsPort"
}
function Save-HostChatOwnership {
    $marker = Join-Path $State 'host-chat-debug-owner'
    if (Test-Path -LiteralPath $marker) { return }
    $stream = [IO.File]::Open($marker, [IO.FileMode]::CreateNew)
    try {
        $bytes = [Text.Encoding]::UTF8.GetBytes("jobsim-host-chat-debug-v1`n")
        $stream.Write($bytes, 0, $bytes.Length)
    }
    finally { $stream.Dispose() }
    Protect-SecretFile $marker
    $receipt = Join-Path $State 'host-chat-ports.json'
    Write-PrivateJson $receipt $HostChatPortLayout
    Protect-SecretFile $receipt
}
function Tool([string]$Name,[string]$Override) {
    if ($Override -match "://|[\r\n]") { throw '工具须为本地可执行路径，无效输入不回显。' }
    if ($Override) { if (!(Test-Path -LiteralPath $Override)) { throw "指定工具不存在：$Name；检查位置=$Override" }; return $Override }
    $command = Get-Command $Name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (!$command) { throw "缺少$Name；请先准备工具。本入口不全局安装。" }
    return $command.Source
}
function Invoke-Tool([string]$Exe,[string[]]$Arguments,[hashtable]$Environment=@{},[string]$OutputFile='',[string]$WorkingDirectory=$Repo,[switch]$CaptureUtf8) {
    if ($Action -eq 'host-run' -and !$HostChatCleaningUp) { Assert-NoHostStop }
    $start = [Diagnostics.ProcessStartInfo]::new()
    $start.FileName=$Exe; $start.WorkingDirectory=$WorkingDirectory; $start.UseShellExecute=$false
    $start.RedirectStandardOutput=$true; $start.RedirectStandardError=$true
    if ($CaptureUtf8) { $start.StandardOutputEncoding = [Text.Encoding]::UTF8 }
    foreach ($argument in $Arguments) { $start.ArgumentList.Add($argument) }
    $start.Environment.Remove('NGROK_AUTHTOKEN') | Out-Null
    foreach ($key in $Environment.Keys) {
        if ($null -eq $Environment[$key]) { $null = $start.Environment.Remove($key) }
        else { $start.Environment[$key] = [string]$Environment[$key] }
    }
    Assert-DiskBudget $State 0
    $process=[Diagnostics.Process]::Start($start)
    if($IsWindows -and ('JobsIMOwnedConsole' -as [type])){[JobsIMOwnedConsole]::Track($process)}
    $stdout=$process.StandardOutput.ReadToEndAsync(); $stderr=$process.StandardError.ReadToEndAsync()
    try {
        while (!$process.WaitForExit(250)) {
            if ($Action -eq 'host-run' -and !$HostChatCleaningUp) { Assert-NoHostStop }
            Assert-DiskBudget $State 0
            if (Test-Path -LiteralPath $Backups) { Assert-DiskBudget $Backups 0 }
            Update-DeploymentProgress
        }
    } catch {
        if (!$process.HasExited) { $process.Kill($true); $process.WaitForExit() }
        throw
    }
    $out=$stdout.GetAwaiter().GetResult(); $err=$stderr.GetAwaiter().GetResult()
    if ($process.ExitCode -ne 0) { throw "工具失败：$([IO.Path]::GetFileName($Exe))，退出码$($process.ExitCode)。不回显可能含连接信息的工具错误。" }
    if ($CaptureUtf8) { return $out }
    if ($OutputFile) { [IO.File]::WriteAllText($OutputFile,$out) } elseif ($out.Trim()) { Write-Host $out.Trim() }
}
# Resolve current official stable tools only after mode/impact confirmation, keeping external PG major unchanged.
function Find-Tools {
    if(!$IsWindows){throw 'Windows原生工具只能在Windows验证。'}
    Find-OperationalTools
    $script:Curl=Tool 'curl.exe' ''
    Assert-DiskBudget $State -Report
    $source=Join-Path $Repo '部署/公共组件/依赖版本'
    $script:Resolver=Join-Path $State 'Tools/dependency-versions.exe'
    Invoke-Tool $Go @('-C',$source,'build','-mod=readonly','-o',$Resolver,'.') @{GOTOOLCHAIN='local';GOWORK='off'}
    $toolRows=[Collections.Generic.List[object]]::new()
    try {
        $script:Go=Resolve-LatestTool 'go' $Go -VersionRows $toolRows
        $script:FzfExecutable=Resolve-LatestTool 'fzf' $FzfExecutable -VersionRows $toolRows
        $candidate=Get-Command 'node.exe' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        $script:Node=Resolve-LatestTool 'node' $(if($candidate){$candidate.Source}else{''}) -VersionRows $toolRows
        $candidate=Get-Command 'nats-server.exe' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        $script:NatsBin=Resolve-LatestTool 'nats-server' $(if($env:JOBS_IM_NATS_BIN){$env:JOBS_IM_NATS_BIN}elseif($candidate){$candidate.Source}else{''}) -VersionRows $toolRows
    } finally {
        Write-ToolVersionTable $toolRows
    }
    $pgMajor=Get-RequiredPostgresMajor
    $pg=Invoke-Capture $PgDump @('--version') 8
    if($pg.code -ne 0 -or $pg.text -notmatch "^pg_dump \(PostgreSQL\) ($pgMajor\.\d+)(?:\s|$)"){throw "此实例需要 PostgreSQL $pgMajor.x 客户端。"}
    $pgVersion=$Matches[1]
    $latest=Invoke-Capture $Resolver @('--tool','postgres','--os','windows','--arch',$script:ToolArch,'--locked-manifest',(Join-Path $Repo '部署/deploy-tools.lock.tsv')) 40
    if($latest.code -ne 0){throw '无法核对 PostgreSQL 官方稳定版本。'}
    $record=Convert-AssetRow $latest.text 'postgres'
    Write-Host "PostgreSQL 官方最新 $($record.version)｜本实例要求 $pgMajor.x｜所用客户端 $pgVersion"
    Write-Host '现有 PostgreSQL 集群的主版本升级需单独迁移和回归。Windows 安装包须有可校验的摘要才可自动准备。'
    if($script:Origin){$Origin.externalPostgreSQL=$(if($DatabaseRoute -eq 'managed'){'owned-business-and-retained-independent-journal'}else{'retained-not-owned'});$Origin|Add-Member -NotePropertyName sharedToolPaths -NotePropertyValue @($Go,$FzfExecutable,$Node,$NatsBin,$PgBin) -Force}
    Invoke-Tool $OpenSSL @('version');Invoke-Tool $PgRestore @('--version')
}
# 调试宿主只复用已准备好的原生工具；标准 run 才负责交互引导。
function Find-InstalledHostChatTool([string]$Name,[string]$Override) {
    if ($Override) {
        $binary = Tool ($Name+'.exe') $Override
        if (!(Test-ToolCandidate $binary $Name)) { throw "显式工具不满足宿主调试原生要求：$Name。" }
        return $binary
    }
    foreach ($candidate in @(Get-Command ($Name+'.exe') -CommandType Application -All -ErrorAction SilentlyContinue)) {
        try {
            if (Test-ToolCandidate $candidate.Source $Name) { return $candidate.Source }
        } catch {
            Write-Host "忽略不可核验的 $Name PATH 候选：$($candidate.Source)"
        }
    }
    $cache = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) "JobsIM/ManagedTools/$RepoId/$Name"
    Assert-PlainPath $cache
    if (Test-Path -LiteralPath $cache -PathType Container) {
        $pattern = '^\d+\.\d+\.\d+-' + $ToolArch + '$'
        $directories = Get-ChildItem -LiteralPath $cache -Directory | Where-Object { $_.Name -cmatch $pattern } |
            Sort-Object { [version]($_.Name.Split('-')[0]) } -Descending
        foreach ($directory in $directories) {
            $receipt = Join-Path $directory.FullName 'asset.json'
            Assert-PlainPath $receipt
            if (!(Test-Path -LiteralPath $receipt -PathType Leaf)) { continue }
            $metadata = [IO.File]::ReadAllText($receipt) | ConvertFrom-Json -AsHashtable
            if ($metadata.tool -cne $Name -or $metadata.version -cne $directory.Name.Split('-')[0] -or
                !$metadata.executable -or [IO.Path]::IsPathRooted($metadata.executable)) { throw '已准备工具的归属收据无效。' }
            $binary = [IO.Path]::GetFullPath((Join-Path $directory.FullName $metadata.executable))
            if (!$binary.StartsWith($directory.FullName + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
                throw '已准备工具的收据路径越界。'
            }
            Assert-PlainPath $binary
            if ((Get-FileHash -LiteralPath $binary -Algorithm SHA256).Hash -cne $metadata.executableSHA) { throw '已准备工具的内容已变化，未执行。' }
            if (Test-ToolCandidate $binary $Name) { return $binary }
        }
    }
    throw "缺少已准备的原生 $Name；请先准备可用工具。"
}
function Initialize-ToolArchitecture {
    $script:ToolArch = switch ([Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()) {
        'X64' { 'amd64' }
        'Arm64' { 'arm64' }
        default { throw '未支持本机原生架构。' }
    }
}
function Find-HostChatTools {
    Initialize-ToolArchitecture
    $script:Go = Find-InstalledHostChatTool 'go' $env:JOBS_IM_GO
    $script:Node = Find-InstalledHostChatTool 'node' $env:JOBS_IM_NODE
    $script:NatsBin = Find-InstalledHostChatTool 'nats-server' $env:JOBS_IM_NATS_BIN
    $script:Curl = Tool 'curl.exe' ''
    Select-DatabaseRoute -HostChat
    if (!$PgBin) { Select-PostgresTools -HostChat }
    Find-OperationalTools
    $pgMajor = Get-RequiredPostgresMajor
    $pgVersion = Invoke-Capture $PgDump @('--version') 8
    if ($pgVersion.code -ne 0 -or $pgVersion.text -notmatch "^pg_dump \(PostgreSQL\) $pgMajor\.\d+(?:\s|$)" -or !(Test-ToolCandidate $PgDump 'postgres')) {
        throw "宿主调试需要原生 PostgreSQL $pgMajor.x。"
    }
    if ($HostChatPortLayout -and $PgProfile -and ($PgProfile.businessPort -ne $HostChatPortLayout.business -or $PgProfile.journalPort -ne $HostChatPortLayout.journal)) {
        throw '宿主调试 PostgreSQL 端口与已登记的集群不一致。'
    }
    Invoke-Tool $OpenSSL @('version')
    Invoke-Tool $PgRestore @('--version')
    if ($script:Origin) {
        $Origin.externalPostgreSQL = 'owned-business-and-retained-independent-journal'
        $Origin | Add-Member -NotePropertyName sharedToolPaths -NotePropertyValue @($Go,$Node,$NatsBin,$PgBin) -Force
    }
}
function Confirm-Action {
    $introStyle = @{}
    if (Test-JobsEnterChoiceColor) {
        $introStyle.ForegroundColor = 'Green'
    }
    Write-Host @introStyle "JobsIM Windows · $Action`nstate=$State`nHTTPS=$HttpsPort；内部角色=$RolePort～$RoleLast"
    Write-Host @introStyle '默认自动准备本实例的两个原生 PostgreSQL 集群。新实例使用 PostgreSQL 19，现有集群使用其对应版本的工具。外部 PostgreSQL 仅用于高级路线。'
    if (!$Yes -and [Console]::IsInputRedirected){throw '需要交互终端；非交互只读检查或明确-Yes（不绕过危险菜单）。'}
    if (!$Yes) {
        do {
            Write-JobsEnterChoiceText '按回车继续，Ctrl+C 取消。' -NoNewline
            $answer = [Console]::ReadLine()
            if ($null -eq $answer) { throw '输入已结束。' }
        } until ($answer.Length -eq 0)
    }
}
function Protect-Directory([string]$Directory) {
    if ((Test-Path -LiteralPath $Directory) -and ((Get-Item -LiteralPath $Directory).Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw '不跟随资源目录junction/链接。' }
    [IO.Directory]::CreateDirectory($Directory) | Out-Null
    $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User
    $acl=[Security.AccessControl.DirectorySecurity]::new()
    $acl.SetAccessRuleProtection($true,$false)
    $acl.SetOwner($sid)
    $rule=[Security.AccessControl.FileSystemAccessRule]::new($sid,'FullControl','ContainerInherit,ObjectInherit','None','Allow')
    $acl.AddAccessRule($rule)
    Set-Acl -LiteralPath $Directory -AclObject $acl
}
# Initialize only a new state or an explicit legacy operational state; undeploy never calls this creator.
function Prepare-State {
    Assert-Owner
    $script:StateInitialExisted=Test-Path -LiteralPath $State
    Protect-Directory $State
    Initialize-Origin
    foreach ($name in @('Application','TLS','Bin','Logs','Secrets','WebDist','Tools')) { Protect-Directory (Join-Path $State $name) }
    $owner=Join-Path $State 'owner.json'
    if (!(Test-Path -LiteralPath $owner)) { Write-PrivateJson $owner @{project=$Repo;user=(Get-CurrentOwnerSID)} }
}
function Server-IsRunning {
    $receipt=Join-Path $State 'process.json'
    if (!(Test-Path -LiteralPath $receipt)) { return $false }
    $r=Get-Content -LiteralPath $receipt -Raw|ConvertFrom-Json
    $p=Get-Process -Id $r.pid -ErrorAction SilentlyContinue
    if (!$p) { return $false }
    if ($p.StartTime.ToUniversalTime().Ticks.ToString() -ne $r.started -or $p.Path -ne (Join-Path $State 'Bin/JobsIMd.exe')) { throw 'PID已复用或身份不匹配，拒绝控制陌生进程。' }
    return $true
}
function Require-Stopped {
    if (Server-IsRunning) { throw '本实例应用仍运行，必须先优雅结束；不强杀或在线备份。' }
    if (Get-NetTCPConnection -State Listen -LocalPort $HttpsPort -ErrorAction SilentlyContinue) { throw '应用端口仍有监听，不能证明应用已停；保留broker。' }
}
# 仅在确认后的真实启动/停止编译原生控制桥；check不执行Add-Type或Win32调用。
function Initialize-OwnedConsole {
    if ('JobsIMOwnedConsole' -as [type]) { return }
    Add-Type -TypeDefinition @'
using System;
using System.Collections;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text;
public static class JobsIMOwnedConsole {
    [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)] struct StartupInfo {
        public int cb; public string reserved, desktop, title; public int x,y,xSize,ySize,xChars,yChars,fill,flags;
        public short show, reservedSize; public IntPtr reservedPointer, input, output, error;
    }
    [StructLayout(LayoutKind.Sequential)] struct ProcessInfo { public IntPtr process, thread; public uint pid, tid; }
    [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)] static extern bool CreateProcessW(string application,StringBuilder command,IntPtr pa,IntPtr ta,bool inherit,uint flags,IntPtr environment,string directory,ref StartupInfo startup,out ProcessInfo information);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr handle);
    [DllImport("kernel32.dll")] public static extern uint GetConsoleCP();
    [DllImport("kernel32.dll")] static extern IntPtr GetStdHandle(int kind);
    [DllImport("kernel32.dll")] static extern bool GetConsoleMode(IntPtr handle,out uint mode);
    [DllImport("kernel32.dll",CharSet=CharSet.Unicode,ExactSpelling=true)] static extern bool WriteConsoleW(IntPtr handle,string text,uint length,out uint written,IntPtr reserved);
    public static void WriteVirtualTerminal(string text) {
        var output=GetStdHandle(-11);
        if(GetConsoleMode(output,out uint mode) && (mode & 4)!=0)
            WriteConsoleW(output,text,(uint)text.Length,out _,IntPtr.Zero);
    }
    [StructLayout(LayoutKind.Sequential)] struct BasicLimit {
        public long processTime,jobTime; public uint flags; public UIntPtr minWorking,maxWorking; public uint activeProcessLimit; public UIntPtr affinity; public uint priority,scheduling;
    }
    [StructLayout(LayoutKind.Sequential)] struct IOCounters { public ulong readOps,writeOps,otherOps,readBytes,writeBytes,otherBytes; }
    [StructLayout(LayoutKind.Sequential)] struct ExtendedLimit { public BasicLimit basic; public IOCounters io; public UIntPtr processMemory,jobMemory,peakProcess,peakJob; }
    [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)] static extern IntPtr CreateJobObjectW(IntPtr security,string name);
    [DllImport("kernel32.dll",SetLastError=true)] static extern bool SetInformationJobObject(IntPtr job,int kind,ref ExtendedLimit limits,uint length);
    [DllImport("kernel32.dll",SetLastError=true)] static extern bool AssignProcessToJobObject(IntPtr job,IntPtr process);
    [DllImport("kernel32.dll",SetLastError=true)] static extern uint ResumeThread(IntPtr thread);
    [DllImport("kernel32.dll",SetLastError=true)] static extern bool TerminateProcess(IntPtr process,uint code);
    static IntPtr ownedJob=IntPtr.Zero;
    static void EnsureJob() {
        if(ownedJob!=IntPtr.Zero) return;
        IntPtr job=CreateJobObjectW(IntPtr.Zero,null);
        if(job==IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error());
        var limits=new ExtendedLimit(); limits.basic.flags=0x2000;
        if(!SetInformationJobObject(job,9,ref limits,(uint)Marshal.SizeOf(limits))) { int error=Marshal.GetLastWin32Error();CloseHandle(job);throw new Win32Exception(error); }
        ownedJob=job;
    }
    public static void Track(Process process) { EnsureJob(); if(process.HasExited) return; if(!AssignProcessToJobObject(ownedJob,process.SafeHandle.DangerousGetHandle()) && !process.HasExited) throw new Win32Exception(Marshal.GetLastWin32Error()); }

    static string Quote(string value) {
        var result=new StringBuilder("\""); int slashes=0;
        foreach(char item in value) {
            if(item=='\\') { slashes++; continue; }
            if(item=='\"') { result.Append('\\',slashes*2+1).Append(item); slashes=0; continue; }
            result.Append('\\',slashes).Append(item); slashes=0;
        }
        return result.Append('\\',slashes*2).Append('"').ToString();
    }
    public static Process Start(string executable,string[] arguments,string directory,IDictionary overrides) {
        const uint CREATE_NEW_PROCESS_GROUP=0x00000200;
        var command=new StringBuilder(Quote(executable)); foreach(string value in arguments) command.Append(' ').Append(Quote(value));
        return StartOwned(executable,command,directory,overrides,CREATE_NEW_PROCESS_GROUP);
    }
    public static string CliArguments(bool instanceCA, bool hasFzf) {
        // 只展开一次带引号的环境变量，关闭 AutoRun 和延迟展开。每个 go run 独立管理可执行文件。
        return " /d /v:off /s /c \"title JobsIM CLI & echo 正在启动 JobsIM CLI... & " +
               "\"%JOBS_IM_CLI_GO%\" -C \"%JOBS_IM_CLI_SOURCE%\" run -mod=readonly -buildvcs=false ./cmd/jobsim" +
               " --server \"%JOBS_IM_CLI_SERVER%\"" + (instanceCA ? " --ca \"%JOBS_IM_CLI_CA%\"" : "") +
               (hasFzf ? " --fzf \"%JOBS_IM_CLI_FZF%\"" : "") +
               " interactive || (pause & exit /b 1) & pause\"";
    }
    public static void StartCli(IDictionary overrides) {
        const uint CREATE_NEW_CONSOLE=0x00000010;
        string executable=System.IO.Path.Combine(Environment.SystemDirectory,"cmd.exe");
        var command=new StringBuilder(Quote(executable)).Append(CliArguments(overrides.Contains("JOBS_IM_CLI_CA"), overrides.Contains("JOBS_IM_CLI_FZF")));
        // 仅释放父进程内的客户端句柄。部署会话继续持有 Job，关掉 CMD 不会结束服务。
        StartOwned(executable,command,Environment.SystemDirectory,overrides,CREATE_NEW_CONSOLE).Dispose();
    }
    // 按调用方选择的控制台模式启动，并在子进程运行前登记本轮归属。
    static Process StartOwned(string executable,StringBuilder command,string directory,IDictionary overrides,uint consoleFlags) {
        EnsureJob();
        if(GetConsoleCP()==0) throw new InvalidOperationException("A real console is required for exact owned-group shutdown");
        var values=new SortedDictionary<string,string>(StringComparer.OrdinalIgnoreCase);
        foreach(DictionaryEntry entry in Environment.GetEnvironmentVariables()) {
            string name=(string)entry.Key; if(!name.StartsWith("JOBS_IM_",StringComparison.OrdinalIgnoreCase) && !name.Equals("PGPASSWORD",StringComparison.OrdinalIgnoreCase) && !name.Equals("NGROK_AUTHTOKEN",StringComparison.OrdinalIgnoreCase)) values[name]=(string)entry.Value;
        }
        foreach(DictionaryEntry entry in overrides) values[(string)entry.Key]=(string)entry.Value;
        var block=new StringBuilder(); foreach(var entry in values) block.Append(entry.Key).Append('=').Append(entry.Value).Append('\0'); block.Append('\0');
        IntPtr environment=Marshal.StringToHGlobalUni(block.ToString()); ProcessInfo information;
        var startup=new StartupInfo(); startup.cb=Marshal.SizeOf(startup);
        try {
            if(!CreateProcessW(executable,command,IntPtr.Zero,IntPtr.Zero,false,consoleFlags|0x00000400|0x00000004,environment,directory,ref startup,out information)) throw new Win32Exception(Marshal.GetLastWin32Error());
            try {
                if(!AssignProcessToJobObject(ownedJob,information.process) || ResumeThread(information.thread)==0xFFFFFFFF) {
                    int error=Marshal.GetLastWin32Error();TerminateProcess(information.process,2);throw new Win32Exception(error);
                }
                var owned=Process.GetProcessById((int)information.pid); var handle=owned.SafeHandle; return owned;
            }
            finally { CloseHandle(information.thread); CloseHandle(information.process); }
        } finally {
            for(int index=0;index<block.Length;index++) Marshal.WriteInt16(environment,index*2,0);
            Marshal.FreeHGlobal(environment);
        }
    }
}
'@
}
# 验证仍是本入口创建的新进程组，再用独立控制助手发送仅该组CTRL_BREAK。
function Stop-OwnedGroup($Process,$Receipt) {
    $null=$Process.SafeHandle
    if (!$Receipt.groupCreated -or $Process.StartTime.ToUniversalTime().Ticks.ToString() -cne [string]$Receipt.started -or $Process.Path -cne [string]$Receipt.path -or (Get-FileHash -Algorithm SHA256 -LiteralPath $Process.Path).Hash -cne [string]$Receipt.sha256) { throw '进程组身份或原工具已改变，拒绝发送信号。' }
    $groupId=[int]$Process.Id
    $source=@"
Add-Type -TypeDefinition 'using System;using System.Runtime.InteropServices;public static class JobsIMConsoleSignal{[DllImport("kernel32.dll",SetLastError=true)]public static extern bool FreeConsole();[DllImport("kernel32.dll",SetLastError=true)]public static extern bool AttachConsole(uint pid);[DllImport("kernel32.dll",SetLastError=true)]public static extern bool GenerateConsoleCtrlEvent(uint kind,uint group);}'
[void][JobsIMConsoleSignal]::FreeConsole()
if(![JobsIMConsoleSignal]::AttachConsole($groupId)){exit 3}
if(![JobsIMConsoleSignal]::GenerateConsoleCtrlEvent(1,$groupId)){exit 4}
Start-Sleep -Milliseconds 100
[void][JobsIMConsoleSignal]::FreeConsole()
"@
    $encoded=[Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($source))
    Invoke-Tool (Join-Path $PSHOME 'pwsh.exe') @('-NoLogo','-NoProfile','-NonInteractive','-EncodedCommand',$encoded)
    if (!$Process.WaitForExit(15000)) { throw '本入口进程组未按时退出，保留资源，不强杀。' }
}
# 只优雅停止新格式本实例应用；旧未知进程组仍要求原运行终端正常退出。
function Stop-Backend {
    if (!(Server-IsRunning)) { return }
    $receipt=Get-Content -LiteralPath (Join-Path $State 'process.json') -Raw|ConvertFrom-Json
    if (!$receipt.PSObject.Properties['groupCreated']) { throw '旧应用无独立进程组收据；请回原终端Ctrl+C，不按名称强杀。' }
    $process=Get-Process -Id $receipt.pid
    try { Stop-OwnedGroup $process $receipt } finally { $process.Dispose() }
}
# 单个秘密文件禁止继承，仅当前用户可读写；不用Unix权限位伪装Windows ACL。
function Protect-SecretFile([string]$Path) {
    $item=Get-Item -LiteralPath $Path
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw '秘密文件不可为链接。' }
    $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User
    $acl=[Security.AccessControl.FileSecurity]::new();$acl.SetAccessRuleProtection($true,$false);$acl.SetOwner($sid)
    $acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new($sid,'FullControl','Allow'))
    Set-Acl -LiteralPath $Path -AclObject $acl
}
# 生成一次私有token与配置，已有材料漂移或缺失时保留并拒绝替换。
function Prepare-Nats {
    foreach($path in @($NatsTokenFile,$NatsConfig,$NatsStore)) { if((Test-Path -LiteralPath $path) -and ((Get-Item -LiteralPath $path).Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'NATS材料不允许链接。'} }
    if (!(Test-Path -LiteralPath $NatsTokenFile)) {
        if((Test-Path -LiteralPath $NatsConfig) -or (Test-Path -LiteralPath $NatsStore)){throw '既有NATS状态缺token，不生成替代秘密。'}
        [IO.File]::WriteAllText($NatsTokenFile,[Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(32)).ToLowerInvariant()+"`n")
    }
    Protect-SecretFile $NatsTokenFile
    $token=[IO.File]::ReadAllText($NatsTokenFile).TrimEnd("`r","`n")
    if ($token -cnotmatch '^[0-9a-f]{64}$') { throw 'NATS token格式无效，不显示或替换原值。' }
    $storeJson=ConvertTo-Json $NatsStore -Compress; $pidJson=ConvertTo-Json (Join-Path $State 'nats-runtime.pid') -Compress; $logJson=ConvertTo-Json (Join-Path $State 'Logs/nats.log') -Compress
    $expected="listen: `"127.0.0.1:$NatsPort`"`npid_file: $pidJson`nlog_file: $logJson`nauthorization { token: `"$token`" }`njetstream { store_dir: $storeJson, max_file_store: $NatsMaxFile, max_memory_store: $NatsMaxMemory }`n"
    if (Test-Path -LiteralPath $NatsConfig) { if([IO.File]::ReadAllText($NatsConfig) -cne $expected){throw 'NATS配置漂移，保留原件，需受控变更。'} } else { [IO.File]::WriteAllText($NatsConfig,$expected) }
    $token='';$expected='';Protect-SecretFile $NatsConfig;Protect-Directory $NatsStore
    Invoke-Tool $NatsBin @('-t','-c',$NatsConfig)
}
# 标准输入网络握手仅传至loopback，错误不回显认证载荷。
function Test-NatsReady {
    $client=[Net.Sockets.TcpClient]::new()
    try {
        $task=$client.ConnectAsync('127.0.0.1',$NatsPort);if(!$task.Wait(1000)){return $false};$task.GetAwaiter().GetResult()
        $stream=$client.GetStream();$stream.ReadTimeout=1000;$stream.WriteTimeout=1000
        $token=[IO.File]::ReadAllText($NatsTokenFile).TrimEnd("`r","`n")
        $bytes=[Text.Encoding]::ASCII.GetBytes("CONNECT {`"auth_token`":`"$token`",`"verbose`":true}`r`nPING`r`n");$token=''
        try{$stream.Write($bytes,0,$bytes.Length)}finally{[Array]::Clear($bytes,0,$bytes.Length)}
        $buffer=[byte[]]::new(4096);$response=''
        while($response.Length -lt 4096 -and !$response.Contains('PONG') -and !$response.Contains('-ERR')){$count=$stream.Read($buffer,0,$buffer.Length);if($count -le 0){break};$response+=[Text.Encoding]::ASCII.GetString($buffer,0,$count)}
        return $response.Contains('PONG') -and $response.Contains('"jetstream":true') -and !$response.Contains('-ERR')
    } catch { return $false } finally { $client.Dispose() }
}
# 按收据查验原broker工具、启动时刻和配置，check不发送任何网络请求。
function Get-OwnedNats {
    $file=Join-Path $State 'nats-process.json';if(!(Test-Path -LiteralPath $file)){return $null}
    $receipt=Get-Content -LiteralPath $file -Raw|ConvertFrom-Json
    $process=Get-Process -Id $receipt.pid -ErrorAction SilentlyContinue;if(!$process){return $null}
    $null=$process.SafeHandle
    if($process.StartTime.ToUniversalTime().Ticks.ToString() -cne $receipt.started -or $process.Path -cne $receipt.path -or (Get-FileHash -Algorithm SHA256 -LiteralPath $receipt.path).Hash -cne $receipt.sha256 -or (Get-FileHash -Algorithm SHA256 -LiteralPath $NatsConfig).Hash -cne $receipt.configSha256){$process.Dispose();throw 'NATS原进程身份或配置不匹配，不接管。'}
    return $process
}
# 应用已停止后停止自有broker，保留所有JetStream数据。
function Stop-Nats {
    Require-Stopped
    $process=Get-OwnedNats;if(!$process){return}
    $receipt=Get-Content -LiteralPath (Join-Path $State 'nats-process.json') -Raw|ConvertFrom-Json
    try { Stop-OwnedGroup $process $receipt } finally { $process.Dispose() }
}
# 自有新进程组只接收配置文件路径，秘密不进命令行或子进程环境。
function Start-Nats {
    Initialize-OwnedConsole;Prepare-Nats
    $process=(Start-ConsoleProcess $NatsBin ([string[]]@('-c',$NatsConfig)) $State @{})
    $script:NatsProcess=$process
    @{pid=$process.Id;started=$process.StartTime.ToUniversalTime().Ticks.ToString();path=$NatsBin;sha256=(Get-FileHash -Algorithm SHA256 -LiteralPath $NatsBin).Hash;configSha256=(Get-FileHash -Algorithm SHA256 -LiteralPath $NatsConfig).Hash;groupCreated=$true}|ConvertTo-Json|Set-Content -LiteralPath (Join-Path $State 'nats-process.json')
    for ($attempt=0; $attempt -lt 20; $attempt++) {
        if ($process.HasExited) { break }
        if (Test-NatsReady) { return }
        Update-DeploymentProgress
        Start-Sleep -Milliseconds 200
    }
    throw 'NATS认证未就绪，拒绝启动应用；保留私有日志和数据。'
}
# 冷态归档必须包含并明确列出broker范围，缺收据不能伪称已停。
function Write-NatsBackupManifest([string]$Path) {
    Stop-Nats
    if(Test-Path -LiteralPath $NatsStore){
        $receiptFile=Join-Path $State 'nats-process.json'
        if(!(Test-Path -LiteralPath $receiptFile) -or !(Test-Path -LiteralPath $NatsConfig) -or !(Test-Path -LiteralPath $NatsTokenFile)){throw 'NATS备份材料不完整，保留原件。'}
        $receipt=Get-Content -LiteralPath $receiptFile -Raw|ConvertFrom-Json
        if((Get-FileHash -Algorithm SHA256 -LiteralPath $NatsConfig).Hash -cne $receipt.configSha256){throw 'NATS配置偏离原收据。'}
        @{component='NATS JetStream';state='stopped-before-archive';store='Application/JetStream';config='Secrets/nats.conf';token='Secrets/'+(Split-Path $NatsTokenFile -Leaf);restoreTested=$false}|ConvertTo-Json|Set-Content -LiteralPath $Path
    } else {@{component='NATS JetStream';state='never-initialized';storeIncluded=$false}|ConvertTo-Json|Set-Content -LiteralPath $Path}
}
function Database-Environment([string]$Role) {
    if($script:DatabaseURLs.ContainsKey($Role)){return $script:DatabaseURLs[$Role]}
    $profile=Read-ManagedPgProfile
    if($profile){return [string]$profile.urls.$Role}
    $name='JOBS_IM_'+$Role.ToUpperInvariant()+'_DATABASE_URL'
    $value=[Environment]::GetEnvironmentVariable($name)
    if (!$value -or $value -notmatch '^postgres(ql)?://') { throw "请预置$name，不能使用同一默认库代替独立角色。" }
    return $value
}
function Pg-Environment([string]$Dsn) {
    $uri=[Uri]$Dsn
    $parts=$uri.UserInfo.Split(':',2)
    if ($parts.Count -ne 2 -or !$uri.Host -or !$uri.AbsolutePath.Trim('/')) { throw 'PostgreSQL 连接需用户名、密码、主机和数据库。' }
    $variables=@{PGCONNECT_TIMEOUT='5';PGHOST=$uri.Host;PGPORT=$(if ($uri.Port -gt 0) {$uri.Port} else {5432});PGUSER=[Uri]::UnescapeDataString($parts[0]);PGPASSWORD=[Uri]::UnescapeDataString($parts[1]);PGDATABASE=[Uri]::UnescapeDataString($uri.AbsolutePath.Trim('/'))}
    foreach ($part in $uri.Query.TrimStart('?').Split('&',[StringSplitOptions]::RemoveEmptyEntries)) {
        $kv=$part.Split('=',2)
        if ($kv.Count -ne 2) { throw '无效的 PostgreSQL 查询参数。' }
        $key=[Uri]::UnescapeDataString($kv[0]);$value=[Uri]::UnescapeDataString($kv[1])
        switch ($key) {
            'sslmode' {$variables.PGSSLMODE=$value}
            'sslrootcert' {$variables.PGSSLROOTCERT=$value}
            'sslcert' {$variables.PGSSLCERT=$value}
            'sslkey' {$variables.PGSSLKEY=$value}
            'connect_timeout' {$variables.PGCONNECT_TIMEOUT=$value}
            default { throw 'PostgreSQL 备份入口不支持此URI参数，拒绝默默改变连接语义。' }
        }
    }
    return $variables
}
function Prepare-TLS {
    $tls=Join-Path $State 'TLS'
    if($Mode -eq 'server'){Prepare-ServerTLS $tls;return}
    if ((Test-Path -LiteralPath "$tls/server.crt") -and (Test-Path -LiteralPath "$tls/server.key") -and (Test-Path -LiteralPath "$tls/ca.crt")) {
        try { Invoke-Tool $OpenSSL @('verify','-x509_strict','-purpose','sslserver','-CAfile',"$tls/ca.crt","$tls/server.crt") }
        catch { throw '现有TLS未通过严格验证，保留CA与全部原件；CA有效才可原CA重签服务端证书，CA缺陷需受控信任迁移。' }
        Invoke-Tool $OpenSSL @('x509','-in',"$tls/server.crt",'-checkend','86400','-noout')
        return
    }
    if (@(Get-ChildItem -LiteralPath $tls -Force).Count -gt 0) { throw 'TLS材料不完整或存在未知内容，保留全部原件并停止。' }
    $staging=Join-Path $State ('.TLS-pending-'+[Guid]::NewGuid().ToString('N'))
    [IO.Directory]::CreateDirectory($staging) | Out-Null
    Invoke-Tool $OpenSSL @('req','-x509','-newkey','rsa:3072','-nodes','-days','365','-keyout',"$staging/ca.key",'-out',"$staging/ca.crt",'-subj','/CN=JobsIM Local Instance CA','-addext','basicConstraints=critical,CA:TRUE','-addext','keyUsage=critical,keyCertSign,cRLSign','-addext','subjectKeyIdentifier=hash')
    Invoke-Tool $OpenSSL @('req','-new','-newkey','rsa:2048','-nodes','-keyout',"$staging/server.key",'-out',"$staging/server.csr",'-subj','/CN=127.0.0.1')
    "subjectAltName=DNS:localhost,IP:127.0.0.1,IP:10.0.2.2`nbasicConstraints=critical,CA:FALSE`nkeyUsage=critical,digitalSignature,keyEncipherment`nextendedKeyUsage=serverAuth`nsubjectKeyIdentifier=hash`nauthorityKeyIdentifier=keyid,issuer" | Set-Content -LiteralPath "$staging/server.ext" -Encoding ascii
    # 与局域网证书使用同一签发方式，避免长路径超出 OpenSSL 自动生成序列号文件名的限制。
    $serial = [Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(16))
    Invoke-Tool $OpenSSL @('x509','-req','-in',"$staging/server.csr",'-CA',"$staging/ca.crt",'-CAkey',"$staging/ca.key",'-set_serial',"0x$serial",'-days','90','-out',"$staging/server.crt",'-extfile',"$staging/server.ext")
    Invoke-Tool $OpenSSL @('verify','-x509_strict','-purpose','sslserver','-CAfile',"$staging/ca.crt","$staging/server.crt")
    # Both calls reject a changed/nonempty destination and never overwrite old keys.
    [IO.Directory]::Delete($tls,$false)
    [IO.Directory]::Move($staging,$tls)
}
# 使用原 CA 和原服务端密钥签发会话证书，原 TLS 文件保持可供回环使用。
function Resolve-BackendCertificate {
    $certificate = Join-Path $State 'TLS/server.crt'
    if ($Mode -ne 'local' -or $AccessMode -ne 'lan') { return $certificate }
    $tls = Join-Path $State 'TLS'
    $ca = Join-Path $tls 'ca.crt'
    $serverKey = Join-Path $tls 'server.key'
    $verify = @('verify','-x509_strict','-purpose','sslserver','-verify_ip',$BindAddress,'-CAfile',$ca)
    $existing = Invoke-Capture $OpenSSL ($verify + @($certificate)) 8
    if ($existing.code -eq 0) { return $certificate }
    $caKey = Join-Path $tls 'ca.key'
    foreach ($path in @($ca,$caKey,$serverKey)) {
        Assert-PlainPath $path
        if (!(Test-Path -LiteralPath $path -PathType Leaf)) { throw '原实例缺少可用 CA 签名材料，无法签发局域网证书。' }
    }
    $script:LanTLSDirectory = Join-Path $State ("Tools/lan-tls-" + $RunId)
    Protect-Directory $LanTLSDirectory
    $request = Join-Path $LanTLSDirectory 'server.csr'
    $extension = Join-Path $LanTLSDirectory 'server.ext'
    $certificate = Join-Path $LanTLSDirectory 'server.crt'
    $serial = [Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(16))
    "subjectAltName=IP:$BindAddress`nbasicConstraints=critical,CA:FALSE`nkeyUsage=critical,digitalSignature,keyEncipherment`nextendedKeyUsage=serverAuth`nsubjectKeyIdentifier=hash`nauthorityKeyIdentifier=keyid,issuer" | Set-Content -LiteralPath $extension -Encoding ascii
    Invoke-Tool $OpenSSL @('req','-new','-key',$serverKey,'-out',$request,'-subj','/CN=JobsIM LAN Debug')
    Invoke-Tool $OpenSSL @('x509','-req','-in',$request,'-CA',$ca,'-CAkey',$caKey,'-set_serial',"0x$serial",'-days','7','-extfile',$extension,'-out',$certificate)
    Invoke-Tool $OpenSSL ($verify + @($certificate))
    return $certificate
}
function Remove-SessionCertificate {
    if (!$LanTLSDirectory -or !(Test-Path -LiteralPath $LanTLSDirectory -PathType Container)) { return }
    foreach ($name in @('server.crt','server.csr','server.ext')) {
        $path = Join-Path $LanTLSDirectory $name
        Assert-PlainPath $path
        [IO.File]::Delete($path)
    }
    [IO.Directory]::Delete($LanTLSDirectory,$false)
    $script:LanTLSDirectory = ''
}
function Backup-Instance([switch]$ForUndeploy) {
    Stop-Backend;Require-Stopped;Stop-Nats
    $beforeBackup=@(Get-ResourceSnapshot)
    $managed=Read-ManagedPgProfile
    if($managed){Initialize-OwnedConsole;Start-ManagedPg}
    try {
    Assert-DiskBudget $Backups (1024*1024);Assert-DiskBudget $Recovery (1024*1024)
    Protect-Directory $Backups;Protect-Directory $Recovery
    if (!(Test-Path -LiteralPath "$Recovery/key.pem")) {
        if (Test-Path -LiteralPath "$Recovery/cert.pem") { throw '恢复密钥缺失，不替换既有密钥。' }
        Invoke-Tool $OpenSSL @('req','-x509','-newkey','rsa:3072','-nodes','-days','3650','-keyout',"$Recovery/key.pem",'-out',"$Recovery/cert.pem",'-subj','/CN=JobsIM Backup Recovery')
    }
    $stem='JobsIM-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'-'+[Guid]::NewGuid().ToString('N')
    $stage=Join-Path $Backups ('.staging-'+$stem)
    Protect-Directory $stage
    Write-NatsBackupManifest (Join-Path $stage 'broker-manifest.json')
    foreach ($role in $Roles) {
        $databaseBytes=Get-DatabaseBudgetBytes $role (Join-Path $stage ($role+'.size'))
        if($databaseBytes -lt 0 -or $databaseBytes -gt (([long]::MaxValue-1048576)/2)){throw '数据库实际大小/预算无效。'}
        [IO.File]::WriteAllText((Join-Path $stage ($role+'.size')),[string]$databaseBytes)
        Assert-DiskBudget $Backups (2L*$databaseBytes+1048576L)
        Invoke-Tool $PgDump @('--format=custom',"--file=$stage/$role.dump") (Pg-Environment (Database-Environment $role))
        Invoke-Tool $PgRestore @('--list',"$stage/$role.dump") @{} "$stage/$role.list"
        if((Get-Item -LiteralPath "$stage/$role.dump").Length -eq 0 -or (Get-Item -LiteralPath "$stage/$role.list").Length -eq 0){throw '数据库dump/list为空，未归档或清理源。'}
    }
    if($managed){Stop-ManagedPg}
    $tarball=Join-Path $stage 'payload.tar.gz'
    # Enumerate exact dumps so the archive never includes itself.
    $privateConnections=@{};foreach($role in $Roles){$privateConnections[$role]=Database-Environment $role};Write-PrivateJson (Join-Path $stage 'database-connections.json') $privateConnections;$privateConnections.Clear()
    $files=@('broker-manifest.json','database-connections.json');foreach($role in $Roles){$files+="$role.dump";$files+="$role.list";$files+="$role.size"}
    $proof=@{};foreach($name in $files){$proof[$name]=(Get-FileHash -LiteralPath (Join-Path $stage $name) -Algorithm SHA256).Hash}
    Write-PrivateJson (Join-Path $stage 'backup-files.sha256.json') $proof;$files+='backup-files.sha256.json'
    Assert-BackupBudget $stage $files
    $sourceItems=@(Get-ChildItem -LiteralPath $State -Force|Where-Object{$_.Name -notin @('transaction.lock','undo.json')}|ForEach-Object{$_.Name})
    $null=Get-ResourceSnapshot
    Invoke-Tool $Tar (@('-czf',$tarball,'-C',$State)+$sourceItems+@('-C',$stage)+$files)
    $archive=Join-Path $Backups ($stem+'.cms')
    Invoke-Tool $OpenSSL @('cms','-encrypt','-aes-256-gcm','-binary','-outform','DER','-in',$tarball,'-out',$archive,"$Recovery/cert.pem")
    $verified=Join-Path $stage 'verified.tar.gz'
    Invoke-Tool $OpenSSL @('cms','-decrypt','-binary','-inform','DER','-in',$archive,'-inkey',"$Recovery/key.pem",'-out',$verified)
    if((Get-FileHash -LiteralPath $tarball -Algorithm SHA256).Hash -cne (Get-FileHash -LiteralPath $verified -Algorithm SHA256).Hash){throw '备份解密字节与原载荷SHA不同，保留源及归档，不清理。'}
    Invoke-Tool $Tar @('-tzf',$verified) @{} ($archive+'.manifest')
    $required=@($files)
    if(Test-Path -LiteralPath (Join-Path $State 'owner.json')){$required+='owner.json'}
    if(Test-Path -LiteralPath (Join-Path $State 'Application/instance.json')){$required+='Application/instance.json'}
    Assert-BackupManifest ($archive+'.manifest') $required
    (Get-FileHash -Algorithm SHA256 -LiteralPath $archive).Hash|Set-Content -LiteralPath ($archive+'.sha256')
    foreach ($name in $files+@('payload.tar.gz','verified.tar.gz')) { Remove-Item -LiteralPath (Join-Path $stage $name) }
    [IO.Directory]::Delete($stage,$false)
    Write-Host "已加密并解密目录验真：$archive`n恢复私钥位于state之外：$Recovery/key.pem"
    Write-Host '不回滚/删除外部journal。此处解密验真不等同隔离数据库恢复演练。'
    if($managed){Stop-ManagedPg}
    $afterBackup=@(Get-ResourceSnapshot)
    $unchangedBefore=@($beforeBackup|Where-Object{$_.path -notmatch '^(Postgres/(business|journal)(/|$)|pg-(business|journal)-process\.json$)'})
    $unchangedAfter=@($afterBackup|Where-Object{$_.path -notmatch '^(Postgres/(business|journal)(/|$)|pg-(business|journal)-process\.json$)'})
    if((Get-SnapshotHash $unchangedBefore) -cne (Get-SnapshotHash $unchangedAfter)){throw '备份期间除 PostgreSQL 外的源资源变化，保留源与原备份，停止清理。'}
    if($ForUndeploy){return [pscustomobject]@{archive=$archive;sha256=(Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash;sourceSnapshot=$afterBackup;recoveryKey=(Join-Path $Recovery 'key.pem');recoveryKeyHash=(Get-FileHash -LiteralPath (Join-Path $Recovery 'key.pem') -Algorithm SHA256).Hash}}
    } finally { if($managed){Stop-ManagedPg} }
}
function Run-Instance {
    $script:DeferDeploymentResults = $Action -ne 'host-run'
    Assert-BackendModuleUpdateComplete (Join-Path $Repo '代码/项目代码/后端/Go')
    Initialize-OwnedConsole
    if([JobsIMOwnedConsole]::GetConsoleCP() -eq 0){throw 'run需要真实Windows控制台以便精确优雅回收本实例进程组。'}
    Stop-Backend;Require-Stopped;Stop-Nats
    if (!$ResetCompleted -and (Test-Path -LiteralPath (Join-Path $State 'Application/instance.json'))) { Backup-Instance }
    $ports=@($HttpsPort,$NatsPort)+@($RolePort..$RoleLast)
    if (@($ports|Select-Object -Unique).Count -ne $ports.Count) { throw '监听端口重复。' }
    foreach ($port in $ports) { if (Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue) { throw "端口$port 被占用，不接管。" } }
    $environment=@{GOTOOLCHAIN='local';JOBS_IM_PUBLIC_URL=$script:PublicURL;PATH=([IO.Path]::GetDirectoryName($Node)+[IO.Path]::PathSeparator+$env:PATH)}
    foreach ($role in $Roles) { $environment['JOBS_IM_'+$role.ToUpperInvariant()+'_DATABASE_URL']=Database-Environment $role }
    $environment.JOBS_IM_DATABASE_URL=$environment.JOBS_IM_IDENTITY_DATABASE_URL
    $environment.JOBS_IM_GOVERNANCE_DATABASE_URL=$environment.JOBS_IM_IDENTITY_DATABASE_URL
    $environment.JOBS_IM_NATS_URL=$NatsUrl;$environment.JOBS_IM_NATS_TOKEN_FILE=$NatsTokenFile
    Set-DeploymentPhase '准备 TLS'
    Prepare-TLS
    $certificate = Resolve-BackendCertificate
    Set-DeploymentPhase '编译 Go 后端'
    Invoke-Tool $Go @('build','-buildvcs=false','-trimpath','-o',"$State/Bin/JobsIMd.exe",'./cmd/jobsimd') $environment '' (Join-Path $Repo '代码/项目代码/后端/Go')
    Set-DeploymentPhase '启动服务并验证 HTTPS'
    if ($Mode -eq 'local' -and $AccessMode -eq 'lan' -and $BindAddress -notin @(Get-WifiPrivateIPv4)) { throw 'Wi-Fi 地址已变更，请重新选择局域网真机调试。' }
    Start-Nats
    $webRoot=Join-Path $State "WebDist/$RunId"
    Protect-Directory $webRoot
    $webRuntime=Join-Path $webRoot 'site'
    $deploymentMode = if ($Mode -eq 'local') { 'debug' } else { 'online' }
    $arguments=[string[]]@('--service','all','--deployment-mode',$deploymentMode,'--addr',"$BindAddress`:$HttpsPort",'--internal-base-port',"$RolePort",'--state-dir',"$State/Application",'--tls-cert',$certificate,'--tls-key',"$State/TLS/server.key",'--web-dir',$webRuntime)
    if ($Mode -eq 'local') { $arguments += '--local-test-registration' }
    if ($Action -eq 'host-run') {
        $arguments += '--host-chat-debug'
    } else {
        Write-CurrentHostProcess
    }
    $script:BackendArguments=$arguments;$script:BackendEnvironment=$environment
    $server=Start-BackendProcess $arguments $environment
    Wait-BackendReady $server
    $bootstrap=Get-Content -LiteralPath "$State/bootstrap.json" -Raw|ConvertFrom-Json
    if ($Mode -eq 'server') { Assert-PublicOrigin $script:PublicURL $bootstrap.deploymentId }
    Write-FrontendBuildReceipt $bootstrap
    Invoke-Tool $OpenSSL @('x509','-in',"$State/TLS/ca.crt",'-noout','-fingerprint','-sha256') @{} "$State/ca.sha256"
    $fingerprint=(Get-Content -LiteralPath "$State/ca.sha256" -Raw).Trim().Split('=',2)[1]
    if (!$script:DeferDeploymentResults) { Write-Host "deploymentId=$($bootstrap.deploymentId)；CA SHA256=$fingerprint" }
    $script:ExpectedDeploymentId=$bootstrap.deploymentId;$script:CaFingerprint=$fingerprint
    Publish-CurrentConnection -SkipQR -HostChat:($Action -eq 'host-run')
    Build-Web $webRoot $webRuntime
    if ($Action -eq 'host-run') {
        Publish-HostChatReady $bootstrap.deploymentId
        Complete-DeploymentProgress '宿主调试已就绪'
        $Lock.Dispose();$script:Lock=$null
        Wait-HostChatSession $server
        return
    }
    if ($script:QuickRequested) { $null = Try-EnableQuick }
    if ($AccessMode -ne 'quick') { Write-PublishedWebEntries }
    Complete-DeploymentProgress '部署就绪'
    Write-FinalDeploymentResults
    Publish-MobileDeployment
    $Lock.Dispose();$script:Lock=$null
    try { Wait-InstanceSession $script:ActiveBackend -ConfirmFirstOpen }
    finally { Stop-Backend;Require-Stopped;Stop-Nats }
}
# The launch receipt binds ready publication and a subsequent stop request to this process.
function Write-CurrentHostProcess {
    $hostProcess = Get-Process -Id $PID
    try {
        Write-PrivateJson (Join-Path $State 'host-process.json') @{
            pid=$PID; started=$hostProcess.StartTime.ToUniversalTime().Ticks.ToString(); runId=$RunId; active=$true
        }
    } finally { $hostProcess.Dispose() }
}
# 只发布通过 TLS、CA 归属、部署 ID 与实际组件字节核验的本轮私有交接。
function Publish-HostChatReady([string]$DeploymentId) {
    Assert-NoHostStop
    $pending = Join-Path $State 'Application/host-chat-pending.json'
    $ready = Join-Path $State 'host-chat-ready.json'
    $publicCA = Join-Path $State 'TLS/ca.crt'
    $identity = Get-HostChatPrivateFileIdentity $pending 32768
    Assert-PlainPath $ready
    Assert-PlainPath $publicCA
    $raw = [IO.File]::ReadAllText($pending)
    $value = $raw | ConvertFrom-Json -AsHashtable
    if ($value -isnot [System.Collections.IDictionary] -or $value.Count -ne 4 -or
        @('url','caFile','bearer','deploymentId' | Where-Object { $value[$_] -isnot [string] }).Count -or
        $value.url -cne $PublicURL -or
        $value.url -cne "https://127.0.0.1:$HttpsPort" -or $value.deploymentId -cne $DeploymentId -or
        [string]::IsNullOrWhiteSpace($DeploymentId) -or [string]$value.bearer -cnotmatch '^[A-Za-z0-9_-]{32,512}$' -or
        [string]::IsNullOrWhiteSpace($value.caFile) -or ![IO.Path]::IsPathFullyQualified($value.caFile) -or
        [IO.Path]::GetFullPath($value.caFile) -ine [IO.Path]::GetFullPath($publicCA)) {
        throw '宿主调试收据与本轮回环 HTTPS、CA 或部署身份不一致。'
    }
    $copy = Join-Path $State "Logs/host-chat-widget-$RunId.tmp"
    Assert-PlainPath $copy
    if (Test-Path -LiteralPath $copy) { throw '本轮组件核验暂存已存在，保留原件。' }
    try {
        Invoke-Tool $Curl @('--disable','--proto','=https','--fail','--silent','--show-error','--noproxy','*','--cacert',$publicCA,'--max-time','5','--max-filesize','1048576','--output',$copy,"$PublicURL/JobsIMHostChat.js")
        $source = Join-Path $Repo '代码/项目依赖/JobsIMKits/代码/项目代码/Web/JobsIMHostChat.js'
        Assert-PlainPath $source
        if ((Get-FileHash -LiteralPath $copy -Algorithm SHA256).Hash -cne (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash) {
            throw 'JobsIM 网关提供的宿主组件与当前源码不一致。'
        }
        Assert-NoHostStop
        if ((Get-SnapshotHash @($identity)) -cne (Get-SnapshotHash @((Get-HostChatPrivateFileIdentity $pending 32768))) -or
            [IO.File]::ReadAllText($pending) -cne $raw) {
            throw '宿主调试候选身份或内容在发布前改变。'
        }
        [IO.File]::Move($pending, $ready)
        $script:HostChatReadyIdentity = $identity
    } finally {
        Assert-PlainPath $copy
        [IO.File]::Delete($copy)
    }
    Write-Host "宿主调试已就绪。私有连接收据：$ready"
}
function Remove-HostChatReady {
    if (!$HostChatReadyIdentity) { return }
    $ready = Join-Path $State 'host-chat-ready.json'
    Assert-PlainPath $ready
    if (Test-Path -LiteralPath $ready) {
        if ((Get-SnapshotHash @($HostChatReadyIdentity)) -cne (Get-SnapshotHash @((Get-HostChatPrivateFileIdentity $ready 32768)))) {
            throw '宿主就绪收据已被替换，保留原件。'
        }
        [IO.File]::Delete($ready)
    }
    $script:HostChatReadyIdentity = $null
}
function Wait-HostChatSession([Diagnostics.Process]$Server) {
    while (!$Server.WaitForExit(500)) {
        if (Test-HostStopRequest) { return }
    }
    if (!(Test-HostStopRequest)) { throw "宿主调试后端已提前退出，退出码 $($Server.ExitCode)。" }
}
# Resolve owner identity only on the real Windows operation path; tests may inject their own explicit fixture identity.
function Get-CurrentOwnerSID {
    return [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
}
# Reject existing ancestors as well as leaf links before every private write or removal.
function Assert-PlainPath([string]$Path) {
    $cursor=[IO.Path]::GetFullPath($Path)
    while($cursor){
        if(Test-Path -LiteralPath $cursor){
            $item=Get-Item -LiteralPath $cursor -Force
            if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw '资源含符号链接或junction，保留并停止。'}
        }
        $next=[IO.Path]::GetDirectoryName($cursor)
        if($next -eq $cursor){break};$cursor=$next
    }
}
# A sidecar lock survives removal of state, so new deployments cannot enter the undo transaction.
function Enter-Transaction {
    Assert-PlainPath $State;Assert-PlainPath $Parent
    if(!(Test-Path -LiteralPath $Parent)){[IO.Directory]::CreateDirectory($Parent)|Out-Null}
    $hash=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($State))).Substring(0,20)
    $script:LockPath=Join-Path $Parent ('.JobsIM-'+$hash+'.lock')
    Assert-PlainPath $LockPath
    try{$script:Lock=[IO.File]::Open($LockPath,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)}
    catch{throw '本实例有部署/反部署事务进行中，未接管锁。'}
}
# Read stable Windows object identity and owner from one handle; never substitute content hashes for file identity.
function Initialize-ResourceIdentity {
    if('JobsIMResourceIdentity' -as [type]){return}
    Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public sealed class JobsIMResourceRecord {
    public string ObjectId; public string OwnerSid; public uint Links; public uint Attributes;
}
public static class JobsIMResourceIdentity {
    [StructLayout(LayoutKind.Sequential)] struct FileIdInfo {
        public ulong VolumeSerialNumber;
        [MarshalAs(UnmanagedType.ByValArray, SizeConst=16)] public byte[] Id;
    }
    [StructLayout(LayoutKind.Sequential)] struct FileInfo {
        public uint Attributes;
        public System.Runtime.InteropServices.ComTypes.FILETIME Creation, Access, Write;
        public uint Volume, SizeHigh, SizeLow, Links, IndexHigh, IndexLow;
    }
    [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)]
    static extern SafeFileHandle CreateFile(string path,uint access,uint share,IntPtr security,uint mode,uint flags,IntPtr template);
    [DllImport("kernel32.dll",SetLastError=true)]
    static extern bool GetFileInformationByHandleEx(SafeFileHandle handle,int kind,out FileIdInfo info,uint size);
    [DllImport("kernel32.dll",SetLastError=true)]
    static extern bool GetFileInformationByHandle(SafeFileHandle handle,out FileInfo info);
    [DllImport("advapi32.dll",SetLastError=true)]
    static extern uint GetSecurityInfo(SafeFileHandle handle,uint type,uint security,out IntPtr owner,out IntPtr group,out IntPtr dacl,out IntPtr sacl,out IntPtr descriptor);
    [DllImport("advapi32.dll",CharSet=CharSet.Unicode,SetLastError=true)]
    static extern bool ConvertSidToStringSid(IntPtr sid,out IntPtr text);
    [DllImport("kernel32.dll")] static extern IntPtr LocalFree(IntPtr value);
    public static JobsIMResourceRecord Read(string path) {
        using(var handle=CreateFile(path,0x20080,7,IntPtr.Zero,3,0x02200000,IntPtr.Zero)) {
            if(handle.IsInvalid)throw new Win32Exception(Marshal.GetLastWin32Error());
            FileInfo basic; FileIdInfo id;
            if(!GetFileInformationByHandle(handle,out basic) || !GetFileInformationByHandleEx(handle,18,out id,(uint)Marshal.SizeOf<FileIdInfo>()))throw new Win32Exception(Marshal.GetLastWin32Error());
            if((basic.Attributes & 0x400)!=0)throw new InvalidOperationException("Reparse resource refused.");
            if((basic.Attributes & 0x10)==0 && basic.Links!=1)throw new InvalidOperationException("Hard-linked file refused.");
            IntPtr owner,group,dacl,sacl,descriptor;
            uint error=GetSecurityInfo(handle,1,1,out owner,out group,out dacl,out sacl,out descriptor);
            if(error!=0)throw new Win32Exception((int)error);
            try {
                IntPtr text;
                if(!ConvertSidToStringSid(owner,out text))throw new Win32Exception(Marshal.GetLastWin32Error());
                try{return new JobsIMResourceRecord{ObjectId=id.VolumeSerialNumber.ToString("X16")+":"+Convert.ToHexString(id.Id),OwnerSid=Marshal.PtrToStringUni(text),Links=basic.Links,Attributes=basic.Attributes};}
                finally{LocalFree(text);}
            }finally{LocalFree(descriptor);}
        }
    }
}
'@
}
function Get-ResourceIdentity([string]$Path) {
    if(!$IsWindows){throw 'Windows文件身份须在Windows原生验证，不能以SHA替代。'}
    Initialize-ResourceIdentity
    $value=[JobsIMResourceIdentity]::Read($Path)
    return [pscustomobject]@{objectId=$value.ObjectId;ownerSid=$value.OwnerSid;links=$value.Links;attributes=$value.Attributes}
}
# Enumerate without following directory links; metadata records are outside the deletion snapshot.
function Get-ResourceSnapshot([string]$Root=$State) {
    Assert-PlainPath $Root
    $rows=[Collections.Generic.List[object]]::new()
    if(!(Test-Path -LiteralPath $Root)){return @()}
    $pending=[Collections.Generic.Stack[string]]::new();$pending.Push($Root)
    while($pending.Count){
        $directory=$pending.Pop()
        foreach($item in @(Get-ChildItem -LiteralPath $directory -Force)){
            if($directory -ceq $Root -and $item.Name -in @('origin.json','undo.json')){continue}
            Assert-PlainPath $item.FullName
            $relative=[IO.Path]::GetRelativePath($Root,$item.FullName).Replace('\','/')
            $identity=Get-ResourceIdentity $item.FullName
            $digest=if($item.PSIsContainer){''}else{(Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash}
            if((Get-SnapshotHash @($identity)) -cne (Get-SnapshotHash @((Get-ResourceIdentity $item.FullName)))){throw '读取清单期间对象身份/归属发生变化，保留。'}
            $rows.Add([pscustomobject]@{path=$relative;type=$(if($item.PSIsContainer){'directory'}else{'file'});sha256=$digest;objectId=$identity.objectId;ownerSid=$identity.ownerSid;links=$identity.links;attributes=$identity.attributes})
            if($item.PSIsContainer){$pending.Push($item.FullName)}
        }
    }
    return @($rows.ToArray()|Sort-Object path)
}
# Stable JSON fingerprints bind the selected source bytes before backup and each destructive step.
function Get-SnapshotHash($Rows) {
    $values=@($Rows|Where-Object{$null -ne $_})
    $text=ConvertTo-Json -InputObject $values -Depth 8 -Compress
    return [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($text)))
}
# Commit origin/undo receipts atomically without printing secrets or replacing unknown files.
function Write-PrivateJson([string]$Path,$Value) {
    Assert-PlainPath $Path
    $temporary=$Path+'.'+[Guid]::NewGuid().ToString('N')+'.tmp'
    [IO.File]::WriteAllText($temporary,($Value|ConvertTo-Json -Depth 16),[Text.UTF8Encoding]::new($false))
    [IO.File]::Move($temporary,$Path,$true)
}
# Only a new empty state can establish a pre-deployment origin; legacy states stay operational but unowned for undo.
function Initialize-Origin {
    $path=Join-Path $State 'origin.json'
    if(Test-Path -LiteralPath $path){
        $script:Origin=Read-Origin
        if($Origin.mode -cne $Mode){throw '实例模式不匹配：本地和服务器必须各用原state。'}
        if($Origin.undoStarted){throw '反部署尚未完成，不能覆盖原点或重新部署。'}
        if(!$Origin.sealed){throw '上次原点未封存，保留现场，不把现状冒充原点。'}
        if((Get-SnapshotHash (Get-ResourceSnapshot)) -cne $Origin.snapshotHash){throw '部署后资源发生后续修改，保留并先核对。'}
        $Origin.sealed=$false;Write-PrivateJson $path $Origin;return
    }
    if(@(Get-ChildItem -LiteralPath $State -Force).Count){$script:Origin=$null;return}
    $script:Origin=[pscustomobject]@{schema=1;project=$Repo;state=$State;user=(Get-CurrentOwnerSID);rootIdentity=(Get-ResourceIdentity $State);before=$(if($script:StateInitialExisted){'empty-directory'}else{'absent'});mode=$Mode;publicURL=$script:PublicURL;sealed=$false;undoStarted=$false;created=[DateTime]::UtcNow.ToString('o');snapshot=@();snapshotHash='';externalPostgreSQL='retained-not-owned';sharedTools='retained-not-owned'}
    Write-PrivateJson $path $Origin
}
# Validate project/user/state binding and the exact supported top-level resource boundary.
function Read-Origin {
    $path=Join-Path $State 'origin.json';Assert-PlainPath $path
    if(!(Test-Path -LiteralPath $path)){throw '缺部署前原点清单：旧实例只可停止/备份，反部署保留并阻断。'}
    $record=Get-Content -LiteralPath $path -Raw|ConvertFrom-Json
    if($record.schema -ne 1 -or $record.project -cne $Repo -or $record.state -cne $State -or $record.user -cne (Get-CurrentOwnerSID) -or $record.before -cnotin @('absent','empty-directory')){throw '原点归属或模式不匹配，未清理。'}
    if(!$record.PSObject.Properties['rootIdentity'] -or (Get-SnapshotHash @($record.rootIdentity)) -cne (Get-SnapshotHash @((Get-ResourceIdentity $State)))){throw '原点缺文件身份或state目录已换壳/换归属，保留并停止。'}
    $allowed=@('Application','TLS','Bin','Logs','Secrets','WebDist','Tools','AccessQR','owner.json','process.json','nats-process.json','nats-runtime.pid','bootstrap.json','ca.sha256','connection.json','frontend-build.json','host-process.json','tunnel-process.json','Postgres','JournalDatabase','pg-business-process.json','pg-journal-process.json','stop-request.json','host-chat-debug-owner','host-chat-ports.json','host-chat-ready.json')
    foreach($row in @($record.snapshot)){
        if(!$row.PSObject.Properties['objectId'] -or !$row.PSObject.Properties['ownerSid'] -or !$row.PSObject.Properties['links'] -or !$row.PSObject.Properties['attributes']){throw '旧清单缺Windows文件身份，保留并阻断清理。'}
        if($row.path -match '(^[\\/]|:|(^|/)\.\.(/|$))' -or $row.type -notin @('file','directory') -or $row.path.Split('/')[0] -notin $allowed){throw '原点包含未知/越界资源，保留并停止。'}
    }
    return $record
}
# Finalize after the application's and broker's own processes have exited, never during live writes.
function Seal-Origin {
    if(!$script:Origin){return}
    $hostFile=Join-Path $State 'host-process.json'
    if(Test-Path -LiteralPath $hostFile){$hostRecord=Get-Content -LiteralPath $hostFile -Raw|ConvertFrom-Json;$hostRecord.active=$false;Write-PrivateJson $hostFile $hostRecord}
    Require-Stopped
    $broker=Get-OwnedNats;if($broker){$broker.Dispose();throw 'NATS仍运行，不能封存资源清单。'}
    $script:Origin.snapshot=@(Get-ResourceSnapshot);$script:Origin.snapshotHash=Get-SnapshotHash $Origin.snapshot;$script:Origin.sealed=$true
    Write-PrivateJson (Join-Path $State 'origin.json') $Origin
}
# Use fzf with explicit rows, a default first row and no inherited shell/default commands.
function Select-KeyboardChoice([string[]]$Items,[string]$Header,[switch]$KeyboardOnly,[switch]$AllowBack,[int]$InitialPosition = 1) {
    $fzf=Find-InstalledFzf
    if ($AllowBack -and $Header -notmatch '←') { $Header += '；← 回到上一页配置' }
    $start=[Diagnostics.ProcessStartInfo]::new();$start.FileName=$fzf;$start.UseShellExecute=$false;$start.RedirectStandardInput=$true;$start.RedirectStandardOutput=$true
    $start.StandardInputEncoding=[Text.UTF8Encoding]::new($false);$start.StandardOutputEncoding=[Text.UTF8Encoding]::new($false)
    foreach($name in @('FZF_DEFAULT_OPTS','FZF_DEFAULT_OPTS_FILE','FZF_DEFAULT_COMMAND')){[void]$start.Environment.Remove($name)}
    foreach($argument in @('--no-multi','--layout=reverse','--height=60%','--border','--delimiter=|','--with-nth=2','--bind=up:up,down:down,esc:abort,ctrl-c:abort',('--header='+$Header))){$start.ArgumentList.Add($argument)}
    if ($KeyboardOnly) {
        foreach ($argument in @('--no-height','--no-sort','--disabled','--bind=up:up,down:down,esc:abort,ctrl-c:abort')) {
            $start.ArgumentList.Add($argument)
        }
    }
    if ($InitialPosition -gt 1) { $start.ArgumentList.Add("--bind=load:pos($InitialPosition)") }
    if ($AllowBack) { $start.ArgumentList.Add('--expect=left,shift-left,alt-left,ctrl-left,ctrl-shift-left,alt-shift-left,ctrl-alt-left,ctrl-alt-shift-left') }
    $process=[Diagnostics.Process]::Start($start)
    try{
        if($IsWindows -and ('JobsIMOwnedConsole' -as [type])){[JobsIMOwnedConsole]::Track($process)}
        $reply=$process.StandardOutput.ReadToEndAsync()
        foreach($item in $Items){$process.StandardInput.WriteLine($item)};$process.StandardInput.Close()
        while(!$process.WaitForExit(150)){
            if($script:ActiveBackend -and $ActiveBackend.HasExited){
                $process.Kill($true);$process.WaitForExit();throw '本次应用已退出，关闭本次菜单并回收会话。'
            }
            if($script:TunnelProcess -and $TunnelProcess.HasExited -and !$script:RecoveringTunnel){$process.Kill($true);$process.WaitForExit();return 'recover-tunnel'}
        }
        $text=$reply.GetAwaiter().GetResult().TrimEnd("`r","`n");$lines=@($text -split '\r?\n'|Where-Object{$_ -ne ''})
        if ($AllowBack -and $process.ExitCode -in @(0,1) -and $lines.Count -gt 0 -and $lines[0] -cmatch '^(?:(?:ctrl|alt|shift)-)*left$') {
            Clear-JobsConfigPendingInput
            return 'back'
        }
        if($process.ExitCode -eq 130 -or ($process.ExitCode -eq 1 -and !$lines.Count)){return 'cancel'}
        if($process.ExitCode -ne 0 -or $lines.Count -ne 1 -or $Items -cnotcontains [string]$lines[0]){throw '选择器失败/空选/非法返回，取消且未清理。'}
        return ([string]$lines[0]).Split('|')[0]
    }finally{if(!$process.HasExited){$process.Kill($true);$process.WaitForExit()};$process.Dispose()}
}
# Default cancel is followed by an independent empty-line confirmation; -Yes cannot bypass either.
function Read-UndeployConfirmation {return [Console]::ReadLine()}
function Confirm-Undeploy([switch]$AllowBack, [switch]$ResumeConfirmation) {
    $checkpoint = Join-Path $State 'undo.json'
    $script:DataChoice = 'preserve'
    if (Test-Path -LiteralPath $checkpoint) {
        Assert-PlainPath $checkpoint
        $script:DataChoice = (Get-Content -LiteralPath $checkpoint -Raw | ConvertFrom-Json).choice
        if ($DataChoice -cnotin @('backup','clear','preserve')) { throw '反部署检查点的数据策略无法识别。' }
    }
    Write-Host "反部署准确范围：$State；外部八域 PostgreSQL、共享SDK、源码、外置备份和解密钥全部保留。"
    if ($DataChoice -eq 'preserve') {
        Write-Host '保留业务数据库与 Application 业务资料；数据库内容取决于此前是否完成归零。'
    }
    while ($true) {
        if (!$ResumeConfirmation) {
            $operation = Select-KeyboardChoice @('cancel|取消并保留全部资源','execute|执行上述反部署') '默认取消，核对范围后选择执行' -AllowBack:$AllowBack
            if ($operation -eq 'back') { return 'back' }
            if ($operation -ne 'execute') { return $false }
        }
        $ResumeConfirmation = $false
        if ($AllowBack) {
            $reply = Read-JobsConfigChoice '最后复核：仅直接回车执行；任意非空输入或EOF取消。' -AllowBack
            if ($reply.Back) { continue }
            $answer = $reply.Answer
        } else {
            Write-JobsEnterChoiceText '最后复核：仅直接回车执行；任意非空输入或EOF取消。'
            $answer = Read-UndeployConfirmation
        }
        return $null -ne $answer -and $answer -ceq ''
    }
}
# Verify stopped host finalization before obtaining the exclusive mutation lock.
function Wait-RunFinalization([int]$Iterations = 100) {
    $file=Join-Path $State 'host-process.json'
    if(!(Test-Path -LiteralPath $file)){return}
    $record=Get-Content -LiteralPath $file -Raw|ConvertFrom-Json
    if([int]$record.pid -eq $PID){return}
    for($index=0;$index -lt $Iterations;$index++){
        $latest=Get-Content -LiteralPath $file -Raw|ConvertFrom-Json
        if($latest.PSObject.Properties['active'] -and !$latest.active){$originFile=Join-Path $State 'origin.json';if(!(Test-Path -LiteralPath $originFile) -or (Get-Content -LiteralPath $originFile -Raw|ConvertFrom-Json).sealed){return}}
        $hostProcess=Get-Process -Id $record.pid -ErrorAction SilentlyContinue
        if(!$hostProcess){return}
        if($hostProcess.StartTime.ToUniversalTime().Ticks.ToString() -cne $record.started){throw '原部署宿主PID已复用，保留资源。'}
        Start-Sleep -Milliseconds 150
    }
    throw '原部署终端仍未完成退出，保留现场；待其结束再反部署。'
}
# Remove only inventory entries, checking the whole remaining tree before every step and journaling successful removals.
function Remove-VerifiedSnapshot($Original,$Journal,$Retained=@()) {
    $rows=@($Original|Sort-Object @{Expression={$_.path.Split('/').Count};Descending=$true},@{Expression={$_.type -eq 'file'};Descending=$true},path)
    foreach($row in $rows){
        if($row.path -in @($Journal.removed) -or $row.path -in @($Retained|ForEach-Object{$_.path})){continue}
        if($Journal.choice -eq 'backup'){
            if(!(Test-Path -LiteralPath $Journal.backup) -or (Get-FileHash -LiteralPath $Journal.backup -Algorithm SHA256).Hash -cne $Journal.backupHash){throw '原备份在清理过程中变化/丢失，停止续清。'}
            if($Journal.PSObject.Properties['recoveryKey'] -and (!(Test-Path -LiteralPath $Journal.recoveryKey) -or (Get-FileHash -LiteralPath $Journal.recoveryKey -Algorithm SHA256).Hash -cne $Journal.recoveryKeyHash)){throw '匹配解密钥变化/丢失，停止续清。'}
        }
        $expected=@($Original|Where-Object{$_.path -notin @($Journal.removed)})
        if((Get-SnapshotHash (Get-ResourceSnapshot)) -cne (Get-SnapshotHash $expected)){throw '确认后源资源变化；保留剩余源与已验备份，停止清理。'}
        $target=Join-Path $State $row.path;Assert-PlainPath $target
        if ($row.path -ceq 'frontend-build.json' -and (Test-Path -LiteralPath (Join-Path $Repo '.jobsim-local/mobile'))) {
            # 仍持有已核对的实例收据时，才可撤回同一期同实例发布的移动资料。
            try { Invoke-MobileDeploymentTool clear }
            catch { Write-Warning '无法撤回本期移动端构建资料，请核对 Node 与 .jobsim-local/mobile 中的实例归属。' }
        }
        $identity=Get-ResourceIdentity $target
        if($identity.objectId -cne $row.objectId -or $identity.ownerSid -cne $row.ownerSid -or $identity.links -ne $row.links -or $identity.attributes -ne $row.attributes){throw '删除前对象身份/归属/链接数发生变化，保留。'}
        if($row.type -eq 'file'){
            if((Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -cne $row.sha256){throw '文件在清理前变化，保留。'}
            [IO.File]::Delete($target)
        }else{[IO.Directory]::Delete($target,$false)}
        $Journal.removed=@($Journal.removed)+$row.path;Write-PrivateJson (Join-Path $State 'undo.json') $Journal
    }
}
# Perform real local inverse operations; external databases remain explicit unresolved resources.
function Undeploy-Instance {
    $origin=Read-Origin
    if(!$origin.sealed){throw '部署原点未封存，未清理。'}
    $journalPath=Join-Path $State 'undo.json'
    if(Test-Path -LiteralPath $journalPath){
        $journal=Get-Content -LiteralPath $journalPath -Raw|ConvertFrom-Json
        if($journal.originHash -cne $origin.snapshotHash -or $journal.choice -cne $DataChoice){throw '已有反部署责任，需沿原数据策略重试。'}
        if($journal.choice -eq 'backup' -and (!(Test-Path -LiteralPath $journal.backup) -or (Get-FileHash -LiteralPath $journal.backup -Algorithm SHA256).Hash -cne $journal.backupHash)){throw '原备份缺失/变化，禁止续清。'}
        if($journal.choice -eq 'backup' -and $journal.PSObject.Properties['recoveryKey'] -and (!(Test-Path -LiteralPath $journal.recoveryKey) -or (Get-FileHash -LiteralPath $journal.recoveryKey -Algorithm SHA256).Hash -cne $journal.recoveryKeyHash)){throw '原匹配解密钥已变化/丢失，未继续。'}
        if($journal.status -in @('local-business-removed-journal-retained','business-removed-recovery-retained')){
            if((Get-SnapshotHash (Get-ResourceSnapshot)) -cne (Get-SnapshotHash (Get-RetainedRecoveryRows $journal.snapshot $journal.choice))){throw '保留journal在反部署后发生变化，未接管。'}
            $script:ExitStatus=2
            if ($journal.choice -eq 'preserve') {
                Write-Host '运行资源已撤回。业务数据库、Application 和恢复资料均保留。'
            } else {
                Write-Host '本轮业务资源已撤回；独立journal/实例身份/匹配恢复材料仍保留，无需重复清理。'
            }
            return
        }
    }else{
        $current=@(Get-ResourceSnapshot)
        if((Get-SnapshotHash $current) -cne $origin.snapshotHash){throw '资源清单与部署封存不符，保留未知或后改对象。'}
        $archive='';$archiveHash=''
        if($DataChoice -eq 'backup'){
            $result=Backup-Instance -ForUndeploy
            $archive=$result.archive;$archiveHash=$result.sha256
            if($result.PSObject.Properties['sourceSnapshot']){$current=@($result.sourceSnapshot)}
            elseif((Get-SnapshotHash (Get-ResourceSnapshot)) -cne $origin.snapshotHash){throw '备份期间源资源变化；保留源和原备份，禁止清理。'}
        }
        $journal=[pscustomobject]@{schema=1;originHash=$origin.snapshotHash;choice=$DataChoice;backup=$archive;backupHash=$archiveHash;snapshot=$current;removed=@();status='removing-local-resources';externalPostgreSQL='retained-not-owned'}
        if($DataChoice -eq 'backup' -and $result.PSObject.Properties['recoveryKey']){$journal|Add-Member -NotePropertyName recoveryKey -NotePropertyValue $result.recoveryKey;$journal|Add-Member -NotePropertyName recoveryKeyHash -NotePropertyValue $result.recoveryKeyHash}
        $origin.undoStarted=$true;Write-PrivateJson (Join-Path $State 'origin.json') $origin;Write-PrivateJson $journalPath $journal
    }
    $snapshot=if($journal.PSObject.Properties['snapshot']){@($journal.snapshot)}else{@($origin.snapshot)}
    $retained=@(Get-RetainedRecoveryRows $snapshot $journal.choice)
    Remove-VerifiedSnapshot $snapshot $journal $retained
    if((Get-SnapshotHash (Get-ResourceSnapshot)) -cne (Get-SnapshotHash $retained)){throw '反部署后仍有未知对象，未宣称回到原点。'}
    Protect-Directory $Backups
    $history=Join-Path $Backups ('undeployment-'+[DateTime]::UtcNow.ToString('yyyyMMddTHHmmssfff')+'-'+[Guid]::NewGuid().ToString('N')+'.json')
    $journal.status=if($retained.Count){'business-removed-recovery-retained'}else{'local-resources-removed-external-pg-retained'}
    $journal|Add-Member -NotePropertyName retained -NotePropertyValue @($retained|ForEach-Object{$_.path}) -Force
    $journal|Add-Member -NotePropertyName partial -NotePropertyValue $true -Force
    $journal|Add-Member -NotePropertyName state -NotePropertyValue $State
    $journal|Add-Member -NotePropertyName origin -NotePropertyValue $origin
    Write-PrivateJson $history $journal
    if($retained.Count){
        $journal.status='business-removed-recovery-retained';Write-PrivateJson $journalPath $journal
        $script:ExitStatus=2
        if ($journal.choice -eq 'preserve') {
            Write-Host "部分反部署：运行资源已撤回。业务数据库、Application 与恢复资料保留于 $State。"
        } else {
            Write-Host "部分反部署：本地业务已撤回；独立journal、Application/instance.json身份、TLS/Secrets/owner及匹配恢复材料保留；state=$State；外置备份/解密钥未清理。"
        }
        return
    }
    foreach($name in @('transaction.lock','undo.json','origin.json')){
        $file=Join-Path $State $name;Assert-PlainPath $file
        if(Test-Path -LiteralPath $file){[IO.File]::Delete($file)}
    }
    if($origin.before -ceq 'absent'){[IO.Directory]::Delete($State,$false)}
    Write-Host "已撤回本项目清单内业务程序/文件/JetStream；审计=$history"
    Write-Host '部分完成：外部PostgreSQL及共享工具仍由维护者保留/处置，未声称数据库已清零或环境完全回原点。'
}

# Fixed built-in description precedes any writable setup or platform/tool checks.
function Show-Introduction {
    $introStyle = @{}
    if (Test-JobsEnterChoiceColor) {
        $introStyle.ForegroundColor = 'Green'
    }
    Write-Host @introStyle 'JobsIM Windows · 本机、同网、临时公网调试或正式 HTTPS 服务。'
    Write-Host @introStyle '按需准备独立业务和日志数据库，写入实例目录。反部署和归零另行确认。'
    Write-Host @introStyle '日志在实例 Logs。Ctrl+C 或关窗停止本轮服务并保留数据。'
}
# A structural plan is usable on a non-Windows host without invoking tools, network, locks or writers.
function Show-ReadOnlyPlan {
    $shownState=if($Mode -and !$ExplicitState){Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) "JobsIM/Instances/$RepoId/$Mode"}else{$State}
    if($Action -eq 'status' -and $IsWindows){
        Assert-Owner
        Write-Host ('本实例后端运行：'+(Server-IsRunning))
        $broker=Get-OwnedNats;Write-Host ('本实例NATS运行：'+[bool]$broker);if($broker){$broker.Dispose()}
        foreach($name in @('business','journal')){
            $receiptFile=Join-Path $State ('pg-'+$name+'-process.json')
            if(Test-Path -LiteralPath $receiptFile){
                $receipt=Get-Content -LiteralPath $receiptFile -Raw|ConvertFrom-Json;$process=Get-Process -Id $receipt.pid -ErrorAction SilentlyContinue
                $owned=$process -and $process.StartTime.ToUniversalTime().Ticks.ToString() -ceq $receipt.started -and $process.Path -ceq $receipt.path
                Write-Host ("本实例 PostgreSQL/$name 运行："+[bool]$owned);if($process){$process.Dispose()}
            }
        }
    }
    [pscustomobject]@{action=$Action;project=$Repo;state=$shownState;mode=$(if($HostChatPortLayout){'host-debug-loopback'}elseif($Mode){$Mode}else{'interactive-fzf'});roles=$Services;httpsPort=$HttpsPort;nats=$NatsUrl;databaseRoute='default native owned business PG + physically independent retained journal; explicit external option; healthy PG19 bin for new instances; existing native clusters use their current major';undo='origin-bound local inverse, external PG/shared tools retained';windowsNativeVerified=$false}|ConvertTo-Json -Depth 5|Write-Host
}
# Capture short bounded tool probes without leaking inherited database credentials into their environment.
function Invoke-Capture([string]$Exe,[string[]]$Arguments,[int]$Seconds=30,[hashtable]$Environment=@{},[string]$InputText,[switch]$CaptureUtf8) {
    $start=[Diagnostics.ProcessStartInfo]::new();$start.FileName=$Exe;$start.UseShellExecute=$false;$start.RedirectStandardOutput=$true;$start.RedirectStandardError=$true
    $withInput = $PSBoundParameters.ContainsKey('InputText')
    if ($withInput) {
        $start.RedirectStandardInput = $true
        $start.StandardInputEncoding = [Text.UTF8Encoding]::new($false)
    }
    if ($withInput -or $CaptureUtf8) { $start.StandardOutputEncoding = [Text.Encoding]::UTF8 }
    foreach($argument in $Arguments){$start.ArgumentList.Add($argument)}
    foreach($name in @($start.Environment.Keys)){if($name -like 'JOBS_IM_*' -or $name -eq 'PGPASSWORD' -or $name -eq 'NGROK_AUTHTOKEN' -or $name -like 'FZF_DEFAULT_*' -or $name -like 'TUNNEL_*'){$start.Environment.Remove($name)|Out-Null}}
    foreach ($name in $Environment.Keys) {
        if ($null -eq $Environment[$name]) { $null = $start.Environment.Remove($name) }
        else { $start.Environment[$name] = [string]$Environment[$name] }
    }
    $process=[Diagnostics.Process]::Start($start);if($IsWindows -and ('JobsIMOwnedConsole' -as [type])){[JobsIMOwnedConsole]::Track($process)};$out=$process.StandardOutput.ReadToEndAsync();$err=$process.StandardError.ReadToEndAsync()
    try{
        if ($withInput) {
            $process.StandardInput.Write($InputText)
            $process.StandardInput.Close()
        }
        if(!(Wait-DeploymentProcess $process ($Seconds*1000))){$process.Kill($true);$process.WaitForExit();return [pscustomobject]@{code=75;text='query timed out'}}
        $text = $out.GetAwaiter().GetResult()
        if (!$withInput -and !$CaptureUtf8) { $text = $text.Trim() }
        return [pscustomobject]@{code=$process.ExitCode;text=$text}
    }finally{
        if ($withInput -and !$process.HasExited) { $process.Kill($true); $process.WaitForExit() }
        $process.Dispose()
    }
}
function Assert-BackendModuleUpdateComplete([string]$Module) {
    $guard=Join-Path $Module '.jobsim-module-update'
    Assert-PlainPath $guard
    if (Test-Path -LiteralPath $guard) {
        throw "后端依赖源码锁存在未结束的更新记录，请核对后再启动：$guard"
    }
}
# Check an isolated copy before giving the operator a choice to update the repository.
function Update-BackendModuleLocks {
    $module=Join-Path $Repo '代码/项目代码/后端/Go'
    Assert-BackendModuleUpdateComplete $module
    $review=Join-Path $State "Tools/module-review-$RunId"
    Protect-Directory $review
    $baseline=Join-Path $review 'baseline.mod'
    foreach ($extension in @('mod','sum')) {
        $original=Join-Path $module "go.$extension"
        Assert-PlainPath $original
        if (Test-Path -LiteralPath $original -PathType Leaf) {
            [IO.File]::Copy($original,(Join-Path $review "baseline.$extension"))
        }
    }
    $common=@('--go-bin',$Go,'--module-dir',$module,'--modfile',$baseline)
    Set-DeploymentPhase '检查 backend 依赖'
    $report=Invoke-Capture $Resolver (@('--module-report','--timeout-seconds','45')+$common) 49
    if ($report.code -ne 0) { Write-Host '后端依赖检查暂不可用，继续使用当前版本。'; return }
    if (!$report.text) { return }
    Write-DeploymentUrls '业务库可更新｜backend｜更新后将回归并写入源码' -Style '1;31'
    foreach ($line in ($report.text -split '\r?\n')) {
        $fields=$line.Split([char]9)
        if ($fields.Count -ne 3 -or $fields[0] -cnotmatch '^[A-Za-z0-9._~/+-]+$' -or
            $fields[1] -cnotmatch '^v[0-9][A-Za-z0-9.+-]*$' -or $fields[2] -cnotmatch '^v[0-9][A-Za-z0-9.+-]*$') {
            Write-Host '后端依赖报告格式无效，继续使用当前版本。'
            return
        }
        Write-Host ('{0} {1} → {2}' -f $fields[0],$fields[1],$fields[2])
    }
    if (!(Test-InteractiveDeploymentConsole)) { return }
    Clear-DeploymentProgress
    Write-JobsEnterChoiceText '直接回车更新源码后端依赖，输入任意字符后回车跳过。'
    if ([Console]::ReadLine() -cne '') { return }
    $reportFile=Join-Path $review 'updates.tsv'
    [IO.File]::WriteAllText($reportFile,($report.text+[Environment]::NewLine),[Text.UTF8Encoding]::new($false))
    Set-DeploymentPhase '下载与回归后端依赖'
    # Preserve the resolver's native Go download and test output in the console.
    $PSNativeCommandUseErrorActionPreference=$false
    $upgrade=@('--upgrade-module-report','--update-report',$reportFile)+$common
    $row = New-DownloadProgress
    try {
        & $Resolver @upgrade | ForEach-Object {
            if ($_ -cmatch '^后端依赖｜归档已缓存 \d+/\d+，下载中 \d+ 字节，已用 \d+ 秒$') {
                Write-DownloadProgress $row $_
            } else {
                Clear-DownloadProgress $row
                $_
            }
        }
    } finally { Clear-DownloadProgress $row }
    Assert-BackendModuleUpdateComplete $module
    if ($LASTEXITCODE -eq 0) { return }
    foreach ($extension in @('mod','sum')) {
        $original=Join-Path $module "go.$extension"
        $comparison=Join-Path $review "baseline.$extension"
        if ((Test-Path -LiteralPath $original) -ne (Test-Path -LiteralPath $comparison) -or
            ((Test-Path -LiteralPath $original) -and (Get-FileHash -LiteralPath $original).Hash -cne (Get-FileHash -LiteralPath $comparison).Hash)) {
            throw '后端依赖更新未完成，且源码清单状态有变化，请核对锁文件和保留的更新记录。'
        }
    }
    Write-Host '后端依赖更新未通过，继续使用原版本。'
}
# Normalize the resolver's eight-column wire contract, accepting only HTTPS official release origins.
function Convert-AssetRow([string]$Line,[string]$ToolName) {
    $fields=$Line.Split([char]9)
    if($fields.Count -ne 8 -or $Line -match '[\r\n]' -or $fields[0] -cne $ToolName -or $fields[1] -cne 'windows' -or $fields[2] -cne $script:ToolArch -or $fields[3] -notmatch '^\d+\.\d+(\.\d+)?$'){throw '工具发行元数据不匹配本机原生架构。'}
    $asset=[pscustomobject]@{tool=$fields[0];os=$fields[1];arch=$fields[2];version=$fields[3];filename=$fields[4];sha256=$fields[5];url=$fields[6];kind=$fields[7]}
    if($asset.kind -eq 'unsupported'){if($asset.filename -cne '-' -or $asset.sha256 -cne '-' -or $asset.url -cne '-'){throw 'unsupported发行元数据格式无效。'};return $asset}
    $url=[Uri]$asset.url
    if($url.Scheme -ne 'https' -or $url.UserInfo -or $url.Host -notin @('go.dev','github.com','nodejs.org') -or $asset.sha256 -notmatch '^[A-Fa-f0-9]{64}$' -or $asset.filename -match '[/\\:]' -or $asset.kind -notin @('zip','binary')){throw '官方工具来源/摘要/文件名无效，不下载。'}
    $expected=switch($ToolName){
        'go'{'https://go.dev/dl/'+$asset.filename}
        'fzf'{'https://github.com/junegunn/fzf/releases/download/v'+$asset.version+'/'+$asset.filename}
        'cloudflared'{'https://github.com/cloudflare/cloudflared/releases/download/'+$asset.version+'/'+$asset.filename}
        'nats-server'{'https://github.com/nats-io/nats-server/releases/download/v'+$asset.version+'/'+$asset.filename}
        'node'{'https://nodejs.org/dist/v'+$asset.version+'/'+$asset.filename}
        default{throw '无可验证Windows工具下载合同。'}
    }
    if($asset.url -cne $expected){throw '工具地址偏离其官方固定版本，停止。'}
    return $asset
}
# Bootstrap only Go/fzf from the maintained official lock; selected-mode checks always query fresh stable metadata.
function Get-BootstrapAsset([string]$ToolName) {
    $rows=@(Import-Csv -LiteralPath (Join-Path $Repo '部署/deploy-tools.lock.tsv') -Delimiter "`t"|Where-Object{$_.tool -ceq $ToolName -and $_.os -ceq 'windows' -and $_.arch -ceq $script:ToolArch})
    if($rows.Count -ne 1){throw '本机架构无唯一引导成品；请显式提供健康的原生Go/fzf。'}
    $row=$rows[0];return Convert-AssetRow (@($row.tool,$row.os,$row.arch,$row.version,$row.filename,$row.sha256,$row.url,$row.kind)-join "`t") $ToolName
}
# Keep the archive transfer on one terminal line, separate from persistent stage records.
function New-DownloadProgress {
    Clear-DeploymentProgress
    return @{ Enabled=(Test-JobsEnterChoiceColor); Width=0; Frame=0; Clock=[Diagnostics.Stopwatch]::StartNew(); Next=0L }
}
function Clear-DownloadProgress($Row) {
    if ($Row.Width) {
        [Console]::Write("`r" + (' ' * $Row.Width) + "`r")
        $Row.Width=0
    }
}
function Write-DownloadProgress($Row,[string]$Text) {
    if (!$Row.Enabled -or $Row.Clock.ElapsedMilliseconds -lt $Row.Next) { return }
    $Row.Next=$Row.Clock.ElapsedMilliseconds+200
    $line=$Text + ' ' + '|/-\'[$Row.Frame]
    $Row.Frame=($Row.Frame+1)%4
    $width=($line -replace '[^\x00-\x7f]','xx').Length
    if ($width -ge [Console]::WindowWidth) {
        $line="$([long][math]::Floor($Row.Clock.Elapsed.TotalSeconds))s " + $line[-1]
        $width=$line.Length
    }
    if ($Row.Width -gt $width) { Clear-DownloadProgress $Row }
    if ($width -lt [Console]::WindowWidth) {
        [Console]::Write("`r" + $line)
        $Row.Width=$width
    }
}
# Render the web cmdlet's measured percentage on one console row, outside PowerShell's host progress pane.
# 仅保留出口地区，不输出公网 IP。沿用当前进程已有代理。
function Get-JobsPublicRegion([string]$Curl) {
    if ($env:JOBS_DOWNLOAD_REGION) {
        $requested = $env:JOBS_DOWNLOAD_REGION.ToUpperInvariant()
        if ($requested -in @('CN','OVERSEAS')) { return $requested }
        return 'unknown'
    }
    if (!$Curl) { return 'unknown' }
    try {
        $lines = @(& $Curl -q -sf --proto '=https' --connect-timeout 2 --max-time 3 --max-filesize 4096 'https://www.cloudflare.com/cdn-cgi/trace' 2>$null | Where-Object { $_ -clike 'loc=*' })
        if ($LASTEXITCODE -eq 0 -and $lines.Count -eq 1 -and $lines[0] -cmatch '^loc=([A-Z]{2})$' -and $Matches[1] -cne 'XX') { return $Matches[1] }
    } catch [Management.Automation.PipelineStoppedException] { throw }
      catch [OperationCanceledException] { throw }
      catch {}
    return 'unknown'
}

# 仅明确大陆可自动使用大陆镜像。镜像持续低速时按实际传输速率选路。
function Get-JobsPublicOrder([string]$Region, [string]$Official, [string]$Mirror, [long]$DirectRate, [long]$MirrorRate) {
    if ($Region -cne 'CN' -or $MirrorRate -le 0) { return $Official }
    if ($MirrorRate -ge 131072 -or $MirrorRate -gt $DirectRate) { return $Mirror, $Official }
    return $Official, $Mirror
}

# 上轮下载失败后，不能把旧出口选出的大陆地址带到新网络。
function Test-JobsMainlandRetry {
    if (![Environment]::SystemDirectory) { return $false }
    $curl = Join-Path ([Environment]::SystemDirectory) 'curl.exe'
    return [IO.File]::Exists($curl) -and (Get-JobsPublicRegion $curl) -ceq 'CN'
}

# 只认可目标文件开头 64 KiB 的 HTTPS 206 响应。拒绝登录页、HTML 拦截、忽略 Range 的大文件。
function Measure-JobsArchiveRate([string]$Curl, [string]$Url) {
    $file = [IO.Path]::GetTempFileName()
    try {
        $stats = & $Curl -q -sfL --proto '=https' --proto-redir '=https' --connect-timeout 2 --max-time 4 --range 0-65535 --max-filesize 65536 --output $file --write-out '%{http_code} %{speed_download}' $Url 2>$null
        if ($LASTEXITCODE -ne 0 -or $stats -notmatch '^206 ([0-9]+)(?:\.[0-9]+)?$') { return 0 }
        $rate = [long]$Matches[1]
        $body = [IO.File]::ReadAllBytes($file)
        if ($body.Length -ne 65536) { return 0 }
        if ($Url.EndsWith('.exe')) {
            if ($body[0] -ne 77 -or $body[1] -ne 90) { return 0 }
        } elseif ([BitConverter]::ToUInt32($body,0) -ne 0x04034b50) { return 0 }
        return $rate
    } catch [Management.Automation.PipelineStoppedException] { throw }
      catch [OperationCanceledException] { throw }
      catch { return 0 }
    finally { [IO.File]::Delete($file) }
}

# 只重排已锁定版本和摘要的公开归档。私有地址、非标准参数和其他发布站保持原样。
function Get-JobsArchiveRoutes([string]$Url, [string]$Sha256) {
    if ($Sha256 -notmatch '^[A-Fa-f0-9]{64}$') { return $Url }
    if ($Url -cmatch '^https://go\.dev/dl/(go[0-9]+\.[0-9]+\.[0-9]+\.windows-(?:amd64|arm64)\.zip)$') {
        $other = 'https://mirrors.aliyun.com/golang/' + $Matches[1]
    } elseif ($Url -cmatch '^https://nodejs\.org/dist/(v[0-9]+\.[0-9]+\.[0-9]+/(?:win-(?:x64|arm64)/node\.exe|node-v[0-9]+\.[0-9]+\.[0-9]+-win-(?:x64|arm64)\.zip))$') {
        $other = 'https://cdn.npmmirror.com/binaries/node/' + $Matches[1]
    } else { return $Url }
    if (![Environment]::SystemDirectory) { return $Url }
    $curl = Join-Path ([Environment]::SystemDirectory) 'curl.exe'
    if (![IO.File]::Exists($curl)) { return $Url }
    $region = Get-JobsPublicRegion $curl
    $directRate = Measure-JobsArchiveRate $curl $Url
    if ($region -cne 'CN') { return $Url }
    $mirrorRate = Measure-JobsArchiveRate $curl $other
    if (!$mirrorRate) { return $Url }
    return Get-JobsPublicOrder $region $Url $other $directRate $mirrorRate
}

function Receive-OfficialArchive([uri]$Url,[string]$Archive,[switch]$CanFallback,[switch]$VerifiedRoute) {
    $request = @{
        Uri = $Url
        OutFile = $Archive
        MaximumRedirection = $(if ($VerifiedRoute) { 5 } else { 0 })
        ConnectionTimeoutSeconds = 15
        OperationTimeoutSeconds = 45
        ErrorAction = 'Stop'
    }
    $row=New-DownloadProgress
    if (!$row.Enabled -and !$CanFallback) {
        Invoke-WebRequest @request -ProgressAction SilentlyContinue
        return
    }
    $download = [PowerShell]::Create()
    $pending = $null
    $percentage = ' --%'
    try {
        $null = $download.AddCommand('Microsoft.PowerShell.Utility\Invoke-WebRequest').AddParameters($request)
        Write-DownloadProgress $row "依赖下载｜$percentage"
        $pending = $download.BeginInvoke()
        $window = [Diagnostics.Stopwatch]::StartNew()
        $previous = 0L
        while (!$pending.AsyncWaitHandle.WaitOne(200)) {
            if ($CanFallback -and $window.Elapsed.TotalSeconds -ge 20) {
                $file = Get-Item -LiteralPath $Archive -ErrorAction SilentlyContinue
                if (!$file -or ($file.Length - $previous) / $window.Elapsed.TotalSeconds -lt 131072) {
                    throw [TimeoutException]::new('当前归档线路持续低速，停止后换源。')
                }
                $previous = $file.Length
                $window.Restart()
            }
            $updates = $download.Streams.Progress.ReadAll()
            if ($updates.Count -gt 0 -and $updates[-1].PercentComplete -ge 0) {
                $percentage = '{0,3}%' -f $updates[-1].PercentComplete
            }
            Write-DownloadProgress $row "依赖下载｜$percentage"
        }
        try { $null = $download.EndInvoke($pending) }
        catch {
            if ($download.Streams.Error.Count -gt 0) { throw $download.Streams.Error[0] }
            if ($download.InvocationStateInfo.Reason) { throw $download.InvocationStateInfo.Reason }
            throw
        }
    } finally {
        try {
            if ($pending -and !$pending.IsCompleted) { $download.Stop() }
            $download.Dispose()
        } finally { Clear-DownloadProgress $row }
    }
    [Console]::WriteLine('依赖下载｜100%')
}
# Download into a private versioned machine cache; no existing executable is overwritten.
function Install-VerifiedTool($Asset,[switch]$SingleAttempt) {
    if($Asset.kind -eq 'unsupported'){throw '官方没有可验证的本架构原生成品，请提供健康候选；不伪造摘要或使用仿真包。'}
    $cache=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) ('JobsIM/ManagedTools/'+$RepoId+'/'+$Asset.tool+'/'+$Asset.version+'-'+$script:ToolArch)
    Assert-PlainPath $cache
    if(Test-Path -LiteralPath $cache){
        $record=Join-Path $cache 'asset.json'
        if(!(Test-Path -LiteralPath $record)){throw '工具缓存无原始来源收据，保留不覆盖。'}
        $metadata=Get-Content -LiteralPath $record -Raw|ConvertFrom-Json
        $binary=Join-Path $cache $metadata.executable
        Assert-PlainPath $binary
        if($metadata.archiveSHA -cne $Asset.sha256 -or (Get-FileHash -LiteralPath $binary -Algorithm SHA256).Hash -cne $metadata.executableSHA){throw '工具缓存已变化，保留并停止。'}
        return $binary
    }
    Assert-DiskBudget $cache (1024*1024)
    $temporary=$cache+'.pending-'+[Guid]::NewGuid().ToString('N');Protect-Directory $temporary
    $archive=Join-Path $temporary $Asset.filename
    Write-DeploymentUrls ('官方工具：'+$Asset.tool+' '+$Asset.version+'；来源='+$Asset.url)
    $routes = @(Get-JobsArchiveRoutes $Asset.url $Asset.sha256)
    $attempt = 0
    $delay=1
    while($true){
        try {
            if ($attempt -gt 0 -and $routes.Count -gt 1 -and !(Test-JobsMainlandRetry)) { $routes = @($Asset.url) }
            $source = $routes[$attempt % $routes.Count]
            $canFallback = $attempt + 1 -lt $routes.Count
            $verifiedRoute = $Asset.tool -in @('go','node')
            if ($verifiedRoute) { Write-DeploymentUrls ('归档下载｜' + $source) }
            Receive-OfficialArchive $source $archive -CanFallback:$canFallback -VerifiedRoute:$verifiedRoute
            break
        }
        catch{
            $exception=$_.Exception
            if($exception -isnot [Net.Http.HttpRequestException] -and $exception -isnot [TimeoutException]){throw}
            if($SingleAttempt -and !$canFallback){throw '本次公网工具获取未完成，可返回本机菜单重试。'}
            $attempt++
            if(Test-Path -LiteralPath $archive){[IO.File]::Delete($archive)}
            Write-Host "网络获取未完成，${delay}秒后重试，Ctrl+C取消。";Wait-DeploymentRetry $delay;$delay=[Math]::Min(15,$delay*2)
        }
    }
    if((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ine $Asset.sha256){throw '下载SHA不匹配，保留现场且不执行。'}
    $payload=Join-Path $temporary 'payload';[IO.Directory]::CreateDirectory($payload)|Out-Null
    if($Asset.kind -eq 'binary'){Assert-DiskBudget $payload (Get-Item -LiteralPath $archive).Length;[IO.File]::Copy($archive,(Join-Path $payload ($Asset.tool+'.exe')))}
    else{
        $zip=[IO.Compression.ZipFile]::OpenRead($archive)
        try{
            $expanded=0L;foreach($entry in $zip.Entries){if($entry.Length -gt [long]::MaxValue-$expanded){throw 'ZIP展开长度溢出。'};$expanded+=$entry.Length}
            Assert-DiskBudget $payload $expanded
            foreach($entry in $zip.Entries){
                $name=$entry.FullName.Replace('\','/')
                if($name -match '(^/|:|(^|/)\.\.(/|$))' -or (($entry.ExternalAttributes -shr 16) -band 61440) -eq 40960){throw '工具归档含链接/逃逸路径，停止。'}
                $target=[IO.Path]::GetFullPath((Join-Path $payload $name))
                if(!$target.StartsWith($payload+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)){throw '解压路径越界。'}
                if($name.EndsWith('/')){[IO.Directory]::CreateDirectory($target)|Out-Null}
                else{[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))|Out-Null;[IO.Compression.ZipFileExtensions]::ExtractToFile($entry,$target,$false)}
            }
        }finally{$zip.Dispose()}
    }
    $leaf=switch($Asset.tool){'go'{'go.exe'};'node'{'node.exe'};'nats-server'{'nats-server.exe'};default{$Asset.tool+'.exe'}}
    $binaries=@(Get-ChildItem -LiteralPath $payload -File -Recurse|Where-Object{$_.Name -ceq $leaf})
    if($binaries.Count -ne 1){throw '原生成品布局不唯一，停止。'}
    $relative=[IO.Path]::GetRelativePath($temporary,$binaries[0].FullName)
    Write-PrivateJson (Join-Path $temporary 'asset.json') @{tool=$Asset.tool;version=$Asset.version;source=$Asset.url;archiveSHA=$Asset.sha256;executable=$relative;executableSHA=(Get-FileHash -LiteralPath $binaries[0].FullName -Algorithm SHA256).Hash;scope='shared-by-local-and-server-instances'}
    [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($cache))|Out-Null
    [IO.Directory]::Move($temporary,$cache)
    return Join-Path $cache $relative
}
function Resolve-WebSource {
    $web = Join-Path $Repo '代码/项目代码/项目代码/Web'
    Assert-PlainPath $web
    try {
        $null = Get-Item -LiteralPath $web -Force -ErrorAction Stop
    } catch [Management.Automation.ItemNotFoundException] {
        $web = Join-Path $Repo '代码/项目代码/前端/Web'
    }
    $package = Join-Path $web 'package.json'
    Assert-PlainPath $package
    if (!(Test-Path -LiteralPath $web -PathType Container) -or !(Test-Path -LiteralPath $package -PathType Leaf)) {
        throw "无法核验 JobsIM Web 源码目录或 package.json：$web"
    }
    return $web
}
# 实际打开文件，避免只有元数据可读的依赖通过预检。
function Test-DeploymentSourceFile([string]$Path) {
    if (![IO.File]::Exists($Path)) { return $false }
    $stream = $null
    try {
        $stream = [IO.File]::OpenRead($Path)
        return $stream.ReadByte() -ge 0
    } catch [IO.IOException], [UnauthorizedAccessException] {
        return $false
    } finally {
        if ($stream) { $stream.Dispose() }
    }
}
function Assert-WebBuildDependencies([string]$Web) {
    $db = Join-Path $Repo '代码/项目依赖/JobsMobileDB/代码/项目代码/Packages/Web'
    $link = Join-Path $Web 'node_modules/@jobs/mobile-db'
    Assert-PlainPath $db
    # npm 的目录联接和符号链接都合法，但最终目标必须是本期的包。
    $samePackage = $false
    if ([IO.Directory]::Exists($db) -and [IO.Directory]::Exists($link)) {
        $target = [IO.Directory]::ResolveLinkTarget($link, $true)
        if ($target -and $target.Exists) {
            $samePackage = if ($IsWindows) {
                (Get-ResourceIdentity $target.FullName).objectId -ceq (Get-ResourceIdentity $db).objectId
            } else {
                [IO.Path]::TrimEndingDirectorySeparator($target.FullName) -ceq $db
            }
        }
    }
    if (!$samePackage) {
        throw "JobsMobileDB 未指向本工程。请检查 $link 并在 $Web 按 package-lock.json 运行 npm ci。"
    }
    $files = @(
        (Join-Path $Web 'node_modules/typescript/bin/tsc')
        (Join-Path $Web 'node_modules/vite/bin/vite.js')
        foreach ($name in @('package.json','index.mjs','index.d.ts','vite.cjs','vite.d.ts')) { Join-Path $db $name }
    )
    foreach ($file in $files) {
        if (!(Test-DeploymentSourceFile $file)) { throw "部署所需 Web 依赖缺失、不可读或为空：$file" }
    }
}
# 核对源码后才允许进入数据库归零或服务生命周期。
function Assert-DeploymentSources {
    $web = Resolve-WebSource
    $website = Join-Path $Repo '官网'
    $sources = @(
        (Join-Path $web 'package-lock.json')
        (Join-Path $web 'vite.config.ts')
        (Join-Path $Repo '代码/项目代码/后端/Go/go.mod')
        (Join-Path $Repo '代码/项目代码/后端/Go/cmd/jobsimd/main.go')
        (Join-Path $Repo '代码/项目依赖/JobsIMKits/代码/项目代码/Web/JobsIMHostChat.js')
        foreach ($leaf in @('index.html','style.css','space.css','website.js','translations.js','diagram-viewport.js','page-jump.css',
            'page-jump.js','Stars.svg','Layers.svg','Globe.svg','earth.js','component-sites.mjs')) {
            Join-Path $website $leaf
        }
        foreach ($leaf in @('index.html','kit.svg','postcard.svg','site.css','site.js','languages.js','report-help.js')) {
            Join-Path $Repo "代码/项目依赖/JobsIMKits/官网/$leaf"
        }
        foreach ($leaf in @('官网/Src/page.html.in','官网/public/site.css','官网/public/report-help.js','官网/public/Results/latest.json',
            '官网/Src/main.mjs','官网/Src/layers.mjs','官网/Src/languages.mjs','官网/Src/measurement.mjs',
            '代码/项目代码/Tests/Example.cpp','代码/项目代码/Tests/Support.hpp','代码/项目代码/Include/jmdb.h')) {
            Join-Path $Repo "代码/项目依赖/JobsMobileDB/$leaf"
        }
        foreach ($platform in @('MacOS','Windows','Ubuntu','Debian','RockyLinux','AlibabaCloudLinux')) {
            Join-Path $Repo "部署/$platform/README.md"
        }
    )
    foreach ($source in $sources) {
        Assert-PlainPath $source
        if (!(Test-DeploymentSourceFile $source)) {
            throw "部署源码预检失败，文件缺失、不可读或为空：$source"
        }
    }
    $mermaid = Join-Path $web 'node_modules/mermaid/dist/mermaid.min.js'
    if (!(Test-DeploymentSourceFile $mermaid)) {
        throw "缺少可用的 Web Mermaid 依赖。请在 $web 按 package-lock.json 运行 npm ci，再重新部署。"
    }
    # 允许复用数据库官网缓存，精确版本由 Vite 按 Web 清单核对。
    foreach ($base in @($web,(Join-Path $Repo '代码/项目依赖/JobsMobileDB/官网'))) {
        $manifest=Join-Path $base 'node_modules/three/package.json'
        $license=Join-Path $base 'node_modules/three/LICENSE'
        if ((Test-DeploymentSourceFile $manifest) -and (Test-DeploymentSourceFile $license)) {
            Assert-WebBuildDependencies $web
            Write-DeploymentUrls '部署源码预检通过。' -Style '32'
            return
        }
    }
    throw "缺少可用的 Three.js 依赖。请在 $web 按 package-lock.json 运行 npm ci，再重新部署。"
}
# Compatibility comes from the modules built by this entry point.
function Get-RequiredToolVersion([string]$ToolName) {
    switch($ToolName){
        'go' {
            $module=Get-Content -LiteralPath (Join-Path $Repo '代码/项目代码/后端/Go/go.mod') -Raw
            if($module -notmatch '(?m)^go[ \t]+(\d+\.\d+(?:\.\d+)?)[ \t]*\r?$'){throw '后端 go.mod 缺少有效的 Go 最低版本。'}
            $minimum=$Matches[1]
            if($minimum.Split('.').Count -eq 2){$minimum+='.0'}
            return [version]$minimum
        }
        'node' {
            $package=Get-Content -LiteralPath (Join-Path (Resolve-WebSource) 'package.json') -Raw | ConvertFrom-Json -AsHashtable
            $engine=$package['engines']['node']
            if($engine -notmatch '^\s*>=\s*(\d+\.\d+\.\d+)\s*$'){throw 'Web package.json 缺少可验证的 Node 最低版本。'}
            return [version]$Matches[1]
        }
    }
}
# Verify PE machine and stable version using the executable itself rather than a directory label.
function Test-ToolCandidate([string]$Path,[string]$ToolName,[string]$Target='',[ref]$DetectedVersion) {
    if(!$Path -or !(Test-Path -LiteralPath $Path -PathType Leaf)){return $false};Assert-PlainPath $Path
    $stream=[IO.File]::OpenRead($Path)
    try{
        $reader=[IO.BinaryReader]::new($stream)
        if($reader.ReadUInt16() -ne 23117){return $false};$stream.Position=60;$offset=$reader.ReadInt32();$stream.Position=$offset
        if($reader.ReadUInt32() -ne 17744){return $false};$machine=$reader.ReadUInt16()
        if($machine -ne $(if($script:ToolArch -eq 'arm64'){43620}else{34404})){return $false}
    }finally{$stream.Dispose()}
    $flag=if($ToolName -eq 'go'){'version'}else{'--version'};$reply=Invoke-Capture $Path @($flag) 8
    $pattern=switch($ToolName){'go'{'^go version go(\d+\.\d+\.\d+)\s'};'node'{'^v(\d+\.\d+\.\d+)$'};'cloudflared'{'^cloudflared version (\d+\.\d+\.\d+)'};'nats-server'{'^nats-server: v(\d+\.\d+\.\d+)'};'postgres'{'^pg_dump \(PostgreSQL\) (\d+\.\d+(?:\.\d+)?)'};default{'^(\d+\.\d+\.\d+)'}}
    if($reply.code -ne 0 -or $reply.text -notmatch $pattern){return $false}
    $version=$Matches[1]
    if ($null -ne $DetectedVersion) { $DetectedVersion.Value=$version }
    if($Target -and [version]$version -lt [version]$Target){return $false}
    $minimum=Get-RequiredToolVersion $ToolName
    if($minimum -and [version]$version -lt $minimum){return $false}
    return $true
}
# Keep long paths outside the fixed-width table while preserving the full text.
function Write-ToolVersionTable([Collections.Generic.List[object]]$Rows) {
    if (!$Rows.Count) { return }
    Clear-DeploymentProgress
    $colored=Test-JobsEnterChoiceColor
    $columns = @('工具', '当前版本', '官方稳定目标', '采用版本', '可执行文件')
    $pathColumn = $columns.Count - 1
    $maxPathWidth = 32
    $widths = [int[]]::new($columns.Count)
    $lines = [Collections.Generic.List[string]]::new()
    $longPaths = [Collections.Generic.List[string]]::new()
    $cells = [Collections.Generic.List[object]]::new()
    $cells.Add($columns)
    foreach ($row in $Rows) {
        $values = @(foreach ($column in $columns) { [string]$row.$column })
        $path = $values[$pathColumn]
        if ($Host.UI.RawUI.LengthInBufferCells($path) -gt $maxPathWidth) {
            $longPaths.Add("可执行文件｜$($values[0])｜$path")
            $suffix = '…'
            for ($index = $path.Length - 1; $index -ge 0; $index--) {
                if ($path[$index] -ne '\' -and $path[$index] -ne '/') { continue }
                $candidate = '…' + $path.Substring($index)
                if ($Host.UI.RawUI.LengthInBufferCells($candidate) -gt $maxPathWidth) { break }
                $suffix = $candidate
            }
            $values[$pathColumn] = $suffix
        }
        $cells.Add($values)
    }
    foreach ($row in $cells) {
        for ($index = 0; $index -lt $columns.Count; $index++) {
            $width = $Host.UI.RawUI.LengthInBufferCells($row[$index])
            $widths[$index] = [Math]::Max($widths[$index], $width)
        }
    }
    $rules = @(foreach ($width in $widths) { '─' * ($width + 2) })
    $lines.Add('┌' + ($rules -join '┬') + '┐')
    for ($rowIndex = 0; $rowIndex -lt $cells.Count; $rowIndex++) {
        $row = $cells[$rowIndex]
        $padded = @(for ($index = 0; $index -lt $columns.Count; $index++) {
            $padding = $widths[$index] - $Host.UI.RawUI.LengthInBufferCells($row[$index])
            ' ' + $row[$index] + (' ' * ($padding + 1))
        })
        $lines.Add('│' + ($padded -join '│') + '│')
        if ($rowIndex -eq 0) { $lines.Add('├' + ($rules -join '┼') + '┤') }
    }
    $lines.Add('└' + ($rules -join '┴') + '┘')
    $lines.AddRange($longPaths)
    $table = $lines -join [Environment]::NewLine
    if ($colored) { Write-Host $table -ForegroundColor Blue }
    else { Write-Host $table }
}

# Fresh stable metadata is queried after mode selection; only classified network errors retry.
function Resolve-LatestTool([string]$ToolName,[string]$Candidate,[switch]$SingleAttempt,[Collections.Generic.List[object]]$VersionRows) {
    $delay=1
    $resolverArgs=@('--tool',$ToolName,'--os','windows','--arch',$script:ToolArch,'--locked-manifest',(Join-Path $Repo '部署/deploy-tools.lock.tsv'))
    if($ToolName -eq 'go'){$resolverArgs+=@('--minimum-go',(Get-RequiredToolVersion 'go').ToString())}
    while($true){
        $reply=Invoke-Capture $script:Resolver $resolverArgs 40
        if($reply.code -eq 0){break};if($reply.code -ne 75){throw '官方稳定版本/摘要查询失败；保留环境，不猜测最新版。'}
        if($SingleAttempt){throw '本次公网工具版本查询暂不可用，本机服务保留，可菜单重试。'}
        Write-Host "查询暂未完成，${delay}秒后重试；Ctrl+C取消。";Wait-DeploymentRetry $delay;$delay=[Math]::Min(15,$delay*2)
    }
    $asset=Convert-AssetRow $reply.text $ToolName
    $current=''
    if (Test-ToolCandidate $Candidate $ToolName $asset.version -DetectedVersion ([ref]$current)) {
        $binary=$Candidate
        $selected=$current
    } else {
        $binary=Install-VerifiedTool $asset -SingleAttempt:$SingleAttempt
        $selected=''
        if (!(Test-ToolCandidate $binary $ToolName $asset.version -DetectedVersion ([ref]$selected))) {
            throw '新工具实际版本/架构/功能检查失败。'
        }
    }
    if ($ToolName -eq 'fzf') { return $binary }
    $ownTable=$null -eq $VersionRows
    if ($ownTable) { $VersionRows=[Collections.Generic.List[object]]::new() }
    $VersionRows.Add([pscustomobject][ordered]@{
        工具=$ToolName
        当前版本=$(if ($current) { $current } else { '未检测到' })
        官方稳定目标=$asset.version
        采用版本=$selected
        可执行文件=$binary
    })
    if ($ownTable) { Write-ToolVersionTable $VersionRows }
    return $binary
}
# 只选活动 Wi-Fi 接口的私有 IPv4，排除回环、虚拟接口及公网地址。
function Get-WifiPrivateIPv4 {
    foreach ($adapter in [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
        if ($adapter.NetworkInterfaceType -ne [Net.NetworkInformation.NetworkInterfaceType]::Wireless80211 -or
            $adapter.OperationalStatus -ne [Net.NetworkInformation.OperationalStatus]::Up) { continue }
        foreach ($entry in $adapter.GetIPProperties().UnicastAddresses) {
            if ($entry.Address.AddressFamily -ne [Net.Sockets.AddressFamily]::InterNetwork) { continue }
            $bytes = $entry.Address.GetAddressBytes()
            if ($bytes[0] -eq 10 -or ($bytes[0] -eq 172 -and $bytes[1] -ge 16 -and $bytes[1] -le 31) -or
                ($bytes[0] -eq 192 -and $bytes[1] -eq 168)) { $entry.Address.ToString() }
        }
    }
}
function Select-LocalAccess([string]$Page = 'address') {
    $addresses = @(Get-WifiPrivateIPv4 | Sort-Object -Unique)
    if (!$addresses.Count) { throw '没有可用的 Wi-Fi 私有 IPv4。请让手机和本机接入同一 Wi-Fi 后重试。' }
    $options = @($addresses | ForEach-Object { "$_|仅开放 HTTPS：${_}:$HttpsPort" }) + @('cancel|取消')
    while ($true) {
        switch ($Page) {
            address {
                $address = Select-KeyboardChoice $options '选择本次同 Wi-Fi 地址及 HTTPS 端口，数据库和内部服务保持回环' -AllowBack
                if ($address -eq 'back') { return 'back' }
                if ($address -notin $addresses) { throw '已取消局域网真机调试。' }
                $script:AccessMode = 'lan'
                $script:BindAddress = $address
                $script:PublicURL = "https://${address}:$HttpsPort"
                $Page = 'delivery'
            }
            delivery {
                $script:QuickRequested = $false
                $delivery = Select-KeyboardChoice @(
                    'lan|局域网 IP（同网真机，默认）',
                    'quick|局域网 IP ＋ 临时 HTTPS 域名（Cloudflare Tunnel）'
                ) '↑/↓ 选择，按回车确认当前项。默认局域网 IP。Esc 取消。' -AllowBack
                if ($delivery -eq 'back') { $Page = 'address'; continue }
                if ($delivery -notin @('lan', 'quick')) { throw '已取消局域网真机调试。' }
                $script:QuickRequested = $delivery -eq 'quick'
                $accessDescription = if ($script:QuickRequested) { '局域网和 Cloudflare Tunnel' } else { '仅局域网' }
                Write-Host "已选本地调试访问方式：$accessDescription。"
                return 'delivery'
            }
        }
    }
}

# Bootstrap minimal menu tools into a machine cache, then select mode before building application resources.
function Select-RunMode {
    if($Mode){throw '-Mode仅供plan审阅；真实运行须通过菜单选择。'}
    Initialize-ToolArchitecture
    $goCandidate=Get-Command 'go.exe' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    $script:Go=if($env:JOBS_IM_GO){$env:JOBS_IM_GO}elseif($goCandidate){$goCandidate.Source}else{''}
    if(!(Test-ToolCandidate $Go 'go')){$script:Go=Install-VerifiedTool (Get-BootstrapAsset 'go')}
    $fzfCandidate=Get-Command 'fzf.exe' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    $fzf=if($env:JOBS_IM_FZF_BIN){$env:JOBS_IM_FZF_BIN}elseif($fzfCandidate){$fzfCandidate.Source}else{''}
    if(!(Test-ToolCandidate $fzf 'fzf')){$fzf=Install-VerifiedTool (Get-BootstrapAsset 'fzf')}
    $script:FzfExecutable=$fzf
    while ($true) {
        $chosen=Select-KeyboardChoice @('local|本地调试（同一 Wi-Fi 真机）','server|正式上线（正式 HTTPS）','cancel|取消') '↑/↓ 选择，回车确认；Esc 取消' -AllowBack:(!$Yes)
        if ($chosen -eq 'back') { Confirm-Action; continue }
        if($chosen -eq 'cancel'){throw '已取消，未构建/启动业务；已验引导缓存可复用。'}
        $script:Mode=$chosen
        $script:QuickRequested = $false
        if(!$ExplicitState){$script:State=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) "JobsIM/Instances/$RepoId/$Mode";$script:Parent=Split-Path $State -Parent}
        $script:Backups=if($env:JOBS_IM_BACKUP_DIR){[IO.Path]::GetFullPath($env:JOBS_IM_BACKUP_DIR)}else{Join-Path $Parent "Backups/$(Split-Path $State -Leaf)"}
        $script:Recovery=if($env:JOBS_IM_RECOVERY_DIR){[IO.Path]::GetFullPath($env:JOBS_IM_RECOVERY_DIR)}else{Join-Path $Parent "RecoveryKeys/$(Split-Path $State -Leaf)"}
        $script:NatsConfig=Join-Path $State 'Secrets/nats.conf';$script:NatsStore=Join-Path $State 'Application/JetStream';$script:NatsTokenFile=if($env:JOBS_IM_NATS_TOKEN_FILE){[IO.Path]::GetFullPath($env:JOBS_IM_NATS_TOKEN_FILE)}else{Join-Path $State 'Secrets/nats.token'}
        $script:PublicURL="https://127.0.0.1:$HttpsPort";$script:BindAddress='127.0.0.1';$script:HealthResolve=@()
        if($Mode -eq 'server'){
            $uri=Assert-ServerURL $env:JOBS_IM_SERVER_URL
            foreach($path in @($env:JOBS_IM_SERVER_CA_FILE,$env:JOBS_IM_SERVER_CERT_FILE,$env:JOBS_IM_SERVER_KEY_FILE)){if(!$path -or !(Test-Path -LiteralPath $path -PathType Leaf)){throw '服务器模式须提供现有CA/证书/私钥，原件只读且不自动换根。'};Assert-PlainPath $path}
            $script:PublicURL=$uri.GetLeftPart([UriPartial]::Authority);$script:BindAddress=if($env:JOBS_IM_SERVER_BIND){$env:JOBS_IM_SERVER_BIND}else{'0.0.0.0'}
            $ip=$null;if(![Net.IPAddress]::TryParse($BindAddress,[ref]$ip)){throw '服务器监听须为明确IP。'}
            $probeAddress = if ($BindAddress -eq '0.0.0.0') { '127.0.0.1' } elseif ($BindAddress -eq '::') { '[::1]' } elseif ($BindAddress.Contains(':')) { "[$BindAddress]" } else { $BindAddress }
            $script:HealthResolve=@('--connect-to',"$($uri.DnsSafeHost):$($uri.Port):${probeAddress}:$HttpsPort")
        }
        if ($Mode -eq 'server') { return }
        $page = 'address'
        while ($true) {
            $page = Select-LocalAccess $page
            if ($page -eq 'back') { break }
            Assert-StatePath
            if ((Invoke-OptionalDatabaseReset deploy -AllowBack) -notcontains 'back') { return }
        }
    }
}
# Server URLs are public HTTPS origins; the external proxy may use a separate listening port.
function Assert-ServerURL([string]$Value) {
    $uri=$null
    if(![Uri]::TryCreate($Value,[UriKind]::Absolute,[ref]$uri) -or $uri.Scheme -cne 'https' -or $uri.UserInfo -or $uri.Query -or $uri.Fragment -or $uri.AbsolutePath -ne '/' -or $uri.Port -le 0 -or $uri.Host -in @('0.0.0.0','::','[::]','localhost') -or $uri.Host -match '^127\.'){throw '正式 URL 须为真实 HTTPS origin，且不含秘密、路径或查询。'}
    return $uri
}
# Stop/backup/undo need only their operational tools; they never download or build application/SDK resources.
function Find-OperationalTools {
    $script:OpenSSL=Tool 'openssl.exe' $env:JOBS_IM_OPENSSL;$script:Tar=Tool 'tar.exe' ''
    if(!$script:PgBin){$profile=Read-ManagedPgProfile;if($profile){$script:PgBin=$profile.bin}elseif($env:JOBS_IM_PG_BIN){$script:PgBin=$env:JOBS_IM_PG_BIN}}
    $script:PgDump=Tool 'pg_dump.exe' $(if($script:PgBin){Join-Path $script:PgBin 'pg_dump.exe'}else{''})
    $script:PgRestore=Tool 'pg_restore.exe' $(if($script:PgBin){Join-Path $script:PgBin 'pg_restore.exe'}else{''})
}

# Reuse only a verified menu tool from PATH/explicit input or this project's managed machine cache.
function Find-InstalledFzf {
    if($script:FzfExecutable){return $script:FzfExecutable}
    if($env:JOBS_IM_FZF_BIN){return Tool 'fzf.exe' $env:JOBS_IM_FZF_BIN}
    $command=Get-Command 'fzf.exe' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if($command){return $command.Source}
    $cache=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) ('JobsIM/ManagedTools/'+$RepoId+'/fzf')
    Assert-PlainPath $cache
    if(Test-Path -LiteralPath $cache){
        foreach($directory in @(Get-ChildItem -LiteralPath $cache -Directory|Sort-Object Name -Descending)){
            Assert-PlainPath $directory.FullName;$file=Join-Path $directory.FullName 'asset.json'
            if(!(Test-Path -LiteralPath $file)){continue}
            $metadata=Get-Content -LiteralPath $file -Raw|ConvertFrom-Json
            $target=[IO.Path]::GetFullPath((Join-Path $directory.FullName $metadata.executable))
            if(!$target.StartsWith($directory.FullName+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)){throw 'fzf缓存收据路径越界。'}
            Assert-PlainPath $target
            if((Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -cne $metadata.executableSHA){throw 'fzf缓存后续变化，未执行。'}
            return $target
        }
    }
    throw '缺可核验的fzf；先准备fzf或使用部署入口引导，反部署不擅自下载依赖。'
}
# Server TLS copies explicit original files into a private staging directory, preserving original CA/key files.
function Prepare-ServerTLS([string]$TLS) {
    $uri=Assert-ServerURL $script:PublicURL
    $inputs=@{ 'ca.crt'=$env:JOBS_IM_SERVER_CA_FILE;'server.crt'=$env:JOBS_IM_SERVER_CERT_FILE;'server.key'=$env:JOBS_IM_SERVER_KEY_FILE }
    foreach($name in $inputs.Keys){Assert-PlainPath $inputs[$name]}
    Invoke-Tool $OpenSSL @('verify','-x509_strict','-purpose','sslserver','-verify_hostname',$uri.DnsSafeHost,'-CAfile',$inputs['ca.crt'],$inputs['server.crt'])
    Invoke-Tool $OpenSSL @('x509','-in',$inputs['server.crt'],'-checkend','86400','-noout')
    $certificate=Invoke-Capture $OpenSSL @('x509','-in',$inputs['server.crt'],'-pubkey','-noout') 10
    $key=Invoke-Capture $OpenSSL @('pkey','-in',$inputs['server.key'],'-pubout') 10
    if($certificate.code -ne 0 -or $key.code -ne 0 -or $certificate.text -cne $key.text){throw '服务器证书与私钥不匹配，未更改旧材料。'}
    if(@(Get-ChildItem -LiteralPath $TLS -Force).Count){
        foreach($name in $inputs.Keys){
            $target=Join-Path $TLS $name
            if(!(Test-Path -LiteralPath $target) -or (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -cne (Get-FileHash -LiteralPath $inputs[$name] -Algorithm SHA256).Hash){throw '服务器TLS发生变化，须受控轮换；本入口不覆盖原点。'}
        }
        return
    }
    $stage=Join-Path $State ('.TLS-server-'+[Guid]::NewGuid().ToString('N'));Protect-Directory $stage
    foreach($name in $inputs.Keys){[IO.File]::Copy($inputs[$name],(Join-Path $stage $name),$false)}
    Protect-SecretFile (Join-Path $stage 'server.key')
    [IO.Directory]::Delete($TLS,$false);[IO.Directory]::Move($stage,$TLS)
}
# Each local LAN run has a fresh download file, separate from the persistent descriptor.
function Get-LanHandoffFile {
    return (Join-Path $State "Tools/lan-handoff-$RunId/phone-connection.json")
}
# The exact binary/process receipt is replaced only by the newly created owned process group.
function Start-BackendProcess([string[]]$Arguments,[hashtable]$Environment) {
    Assert-NoHostStop
    $launchEnvironment = $Environment.Clone()
    # 仅后端可接收来电推送环境及私有文件路径。
    foreach ($suffix in @('ENVIRONMENT', 'BUNDLE_ID', 'CERT_FILE', 'KEY_FILE')) {
        $name = 'JOBS_IM_APNS_VOIP_' + $suffix
        $value = [Environment]::GetEnvironmentVariable($name, 'Process')
        if (![string]::IsNullOrEmpty($value)) { $launchEnvironment[$name] = $value }
    }
    $launchEnvironment.Remove('JOBS_IM_LAN_CONNECTION_FILE')
    $launchEnvironment.Remove('JOBS_IM_NGROK_CA_SHARE')
    $launchEnvironment.NGROK_AUTHTOKEN = $null
    if ($Mode -eq 'local' -and $AccessMode -in @('lan','quick')) {
        $handoff = Get-LanHandoffFile
        $directory = Split-Path $handoff -Parent
        Assert-PlainPath $directory
        if ($script:LanHandoffDirectory -cne $directory) {
            if (Test-Path -LiteralPath $directory) { throw '本轮局域网下载目录已存在，拒绝接管。' }
            Protect-Directory $directory
            $script:LanHandoffDirectory = $directory
        } elseif (!(Test-Path -LiteralPath $directory -PathType Container)) {
            throw '本轮局域网下载目录已不可用。'
        }
        $launchEnvironment.JOBS_IM_LAN_CONNECTION_FILE = $handoff
        if ($AccessMode -eq 'lan' -and (Test-NgrokCaShareAvailable)) {
            $launchEnvironment.JOBS_IM_NGROK_CA_SHARE = 'on-demand'
            $launchEnvironment.NGROK_AUTHTOKEN = $env:NGROK_AUTHTOKEN
        }
    }
    $server=(Start-ConsoleProcess (Join-Path $State 'Bin/JobsIMd.exe') $Arguments $Repo $launchEnvironment)
    Write-PrivateJson (Join-Path $State 'process.json') @{pid=$server.Id;started=$server.StartTime.ToUniversalTime().Ticks.ToString();path=(Join-Path $State 'Bin/JobsIMd.exe');sha256=(Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $State 'Bin/JobsIMd.exe')).Hash;groupCreated=$true}
    $script:ActiveBackend=$server
    return $server
}
# 检查源站 HTTPS 与实例 CA，即使后端已配置公网 origin。
function Wait-BackendReady($Server,[string]$Origin=$script:PublicURL) {
    for ($attempt=0; $attempt -lt 40; $attempt++) {
        if ($Server.HasExited) { throw '本次应用在健康检查前退出。' }
        Update-DeploymentProgress
        try {
            $arguments=@('--disable','--proto','=https','--fail','--silent','--show-error','--max-time','2',
                '--noproxy','*','--cacert',"$State/TLS/ca.crt") + $script:HealthResolve
            Invoke-Tool $Curl ($arguments+@($Origin+'/api/bootstrap')) @{} (Join-Path $State 'bootstrap.json')
            return
        } catch { Start-Sleep -Milliseconds 250 }
    }
    throw '本次严格HTTPS bootstrap未就绪，不开放网页。'
}
# Compare the external system-trusted response against the just-verified instance.
function Assert-PublicOrigin([string]$Origin,[string]$ExpectedId) {
    if (!$ExpectedId) { throw '本机实例身份缺失，未发布公网地址。' }
    $base=@('--disable','--proto','=https','--fail','--silent','--show-error','--max-time','10')
    $trust = @{CURL_CA_BUNDLE=$null; SSL_CERT_FILE=$null; SSL_CERT_DIR=$null}
    Invoke-Tool $Curl ($base+@("$Origin/api/health")) $trust (Join-Path $State 'Logs/public-health.json')
    Invoke-Tool $Curl ($base+@("$Origin/api/bootstrap")) $trust (Join-Path $State 'Logs/public-bootstrap.json')
    $remote=(Get-Content -LiteralPath (Join-Path $State 'Logs/public-bootstrap.json') -Raw | ConvertFrom-Json).deploymentId
    if ($remote -cne $ExpectedId) { throw '公开入口身份与本机实例不符。' }
}
# 等待公网 DNS 和 Cloudflare 边缘就绪，信任链或实例身份错误立即停止。
function Wait-QuickPublicOrigin([string]$Origin,[string]$ExpectedId) {
    if (!$ExpectedId) { throw '本机实例身份缺失，未发布公网地址。' }
    Write-QuickDiagnostic 'Cloudflare 隧道已连接，正在等待临时域名 DNS 与公网 HTTPS 健康（最多 60 秒）。'
    if ($script:DeploymentProgress) { Set-DeploymentPhase '等待临时公网 HTTPS' }
    $clock=[Diagnostics.Stopwatch]::StartNew()
    $trust=@{CURL_CA_BUNDLE=$null; SSL_CERT_FILE=$null; SSL_CERT_DIR=$null}
    foreach ($endpoint in @('health','bootstrap')) {
        $responseFile=Join-Path $State "Logs/public-$endpoint.json"
        $lastFailure='等待预算已耗尽'
        for (;;) {
            if ($TunnelProcess.HasExited) { throw 'cloudflared 在公网验证期间退出。' }
            $remaining=60 - $clock.Elapsed.TotalSeconds
            if ($remaining -lt 0.001) {
                Write-QuickDiagnostic "等候公网 HTTPS 超时，/api/${endpoint} 最后一次结果为 $lastFailure。"
                throw [TimeoutException]::new('临时域名尚未通过公网 HTTPS 检查。')
            }
            $timeout=[Math]::Min(5,$remaining)
            $maxTime=$timeout.ToString('0.000',[Globalization.CultureInfo]::InvariantCulture)
            $arguments=@('--disable','--proto','=https','--silent','--show-error','--max-time',$maxTime,
                '--output',$responseFile,'--write-out','%{http_code}',"$Origin/api/$endpoint")
            [IO.File]::Delete($responseFile)
            $probe=Invoke-Capture $Curl $arguments ([int][Math]::Ceiling($timeout)+1) $trust
            if ($probe.code -eq 0 -and $probe.text -ceq '200') { break }
            $lastFailure=if ($probe.code -ne 0) {
                if ($probe.code -in @(5,6)) { "DNS 解析失败（curl $($probe.code)）" }
                else { "curl 退出码 $($probe.code)" }
            } elseif ($probe.text -cmatch '^\d{3}$') { "HTTP $($probe.text)" }
            else { '未收到有效 HTTP 状态' }
            if ($probe.code -notin @(5,6,7,28,52,55,56,75) -and
                !($probe.code -eq 0 -and $probe.text -in @('502','503','504','530'))) {
                Write-QuickDiagnostic "公网 HTTPS 校验失败，/api/${endpoint} 返回 $lastFailure。"
                throw '公网 HTTPS 校验未通过。'
            }
            Update-DeploymentProgress
            $pause=[int][Math]::Min(2000,[Math]::Max(0,60000-$clock.Elapsed.TotalMilliseconds))
            Wait-DeploymentRetry -Milliseconds $pause
        }
    }
    $bootstrap=Get-Content -LiteralPath (Join-Path $State 'Logs/public-bootstrap.json') -Raw | ConvertFrom-Json -AsHashtable
    if ($null -eq $bootstrap -or $bootstrap['deploymentId'] -cne $ExpectedId) {
        Write-QuickDiagnostic '临时域名返回的部署身份与本机不符。'
        throw '公开入口身份与本机实例不符。'
    }
    if ($TunnelProcess.HasExited) { throw 'cloudflared 在发布连接地址前退出。' }
}
function Write-FrontendBuildReceipt($Bootstrap) {
    $stored=Get-Content -LiteralPath (Join-Path $State 'Application/instance.json') -Raw | ConvertFrom-Json
    $deployment=[string]$Bootstrap.deploymentId
    if ($deployment -cnotmatch '^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$' -or $deployment -cne [string]$stored.deploymentId) {
        throw 'HTTPS 实例身份与部署收据不符。'
    }
    $url=[Uri]$script:PublicURL
    $origin="https://$($url.Host):$($url.Port)"
    $buildMode=if ($Mode -eq 'local') { 'debug' } else { 'online' }
    $label=if ($buildMode -eq 'debug') { '本地调试（同一 Wi-Fi）' } else { '正式上线' }
    $receipt=Join-Path $State 'frontend-build.json'
    Write-PrivateJson $receipt @{mode=$buildMode;url=$origin;deploymentId=$deployment}
    $lines=@("部署方式：$label","JobsIM HTTPS 网关：$origin","前端构建收据：$receipt")
    if ($buildMode -eq 'debug') { $lines+=("调试公开 CA："+(Join-Path $State 'TLS/ca.crt')) }
    $lines | Add-Content -LiteralPath (Join-Path $State 'Logs/frontend-build.log') -Encoding utf8
    if (!$script:DeferDeploymentResults) {
        Write-JobsEnterChoiceText $lines[0]
        Write-DeploymentUrls $lines[1] -Style '1'
        $lines | Select-Object -Skip 2 | ForEach-Object { Write-Host $_ }
    }
}
function Build-Web([string]$WebRoot,[string]$Runtime) {
    # Invoke npm as JavaScript so cmd.exe never reinterprets state paths.
    $nodeDirectory=[IO.Path]::GetDirectoryName($Node)
    $npmCLI=Join-Path $nodeDirectory 'node_modules/npm/bin/npm-cli.js'
    if (!(Test-Path -LiteralPath $npmCLI -PathType Leaf)) { throw '所选 Node 缺配套 npm CLI。' }
    $candidate=Join-Path $WebRoot 'candidate'
    $frontend=@{
        PATH=($nodeDirectory+[IO.Path]::PathSeparator+$env:PATH)
        JOBS_IM_FRONTEND_BUILD_RECEIPT=(Join-Path $State 'frontend-build.json')
        JOBS_IM_FRONTEND_PUBLIC_CA_FILE=$(if ($Mode -eq 'local') { Join-Path $State 'TLS/ca.crt' } else { '' })
    }
    Set-DeploymentPhase '编译 Web'
    Invoke-Tool $Node @($npmCLI,'run','build','--','--outDir',$candidate) $frontend '' (Resolve-WebSource)
    foreach ($leaf in @('index.html','frontend-build.json',
        'website/index.html','website/style.css','website/space.css','website/website.js','website/translations.js',
        'website/diagram-viewport.js','website/page-jump.css','website/page-jump.js','website/Stars.svg','website/Layers.svg',
        'website/Globe.svg','website/earth.js','website/deployment-flowcharts.json','website/architecture-flowcharts.json','website/mermaid.min.js',
        'website/JobsIMKits/index.html','website/JobsIMKits/kit.svg','website/JobsIMKits/postcard.svg',
        'website/JobsIMKits/site.css','website/JobsIMKits/site.js','website/JobsIMKits/languages.js','website/JobsIMKits/report-help.js',
        'website/JobsMobileDB/index.html','website/JobsMobileDB/site.css','website/JobsMobileDB/report-help.js','website/JobsMobileDB/Results/latest.json',
        'website/JobsMobileDB/Dist/main.js','website/JobsMobileDB/Dist/layers.js','website/JobsMobileDB/Dist/THREE-LICENSE.txt',
        'website/JobsMobileDB/Dist/Example.cpp.txt','website/JobsMobileDB/Dist/Support.hpp.txt','website/JobsMobileDB/Dist/jmdb.h.txt')) {
        $asset=Join-Path $candidate $leaf
        Assert-PlainPath $asset
        if (!(Test-Path -LiteralPath $asset -PathType Leaf) -or (Get-Item -LiteralPath $asset).Length -eq 0) {
            throw "Web 运行资产不完整：$leaf"
        }
    }
    $archive=Join-Path $WebRoot 'frontend-web.tar.gz'
    $temporary=$archive+'.tmp'
    Invoke-Tool $Tar @('-czf',$temporary,'-C',$candidate,'.')
    [IO.File]::Move($temporary,$archive)
    [IO.Directory]::Move($candidate,$Runtime)
    $message="Web 构建归档：$archive"
    if ($script:DeferDeploymentResults) { $script:DeploymentResultValues['Web 构建归档']=$archive }
    else { Write-Host $message }
    $message | Add-Content -LiteralPath (Join-Path $State 'Logs/frontend-build.log') -Encoding utf8
}
# 仅在最终输出处标记数字，日志和抛出的异常保留原文。
function Format-JobsExitCode([string]$Text, [switch]$ToError) {
    if ($Text -notmatch '退出码' -or !(Test-JobsEnterChoiceColor) -or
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

# 双写本轮穿透诊断，日志版本保留纯文本。
function Write-QuickDiagnostic([string]$Message) {
    Write-DeploymentUrls (Format-JobsExitCode $Message)
    $Message | Add-Content -LiteralPath (Join-Path $State 'Logs/quick-diagnostics.log') -Encoding utf8
}
# Quick Tunnel uses an empty session config, strict custom origin CA/SAN and no inherited account/TUNNEL state.
function Start-QuickTunnel {
    $config=Join-Path $State 'Secrets/quick-session.yml';[IO.File]::WriteAllText($config,"{}`n");Protect-SecretFile $config
    $log=Join-Path $State ('Logs/quick-tunnel-'+[Guid]::NewGuid().ToString('N')+'.log')
    if(Test-Path -LiteralPath $log){throw '旧隧道日志需先按原点反部署或归档；不从旧日志提取新URL。'}
    Write-QuickDiagnostic "正在分配 Cloudflare 临时域名，本轮 cloudflared 日志：$log"
    $environment=@{};foreach($name in [Environment]::GetEnvironmentVariables().Keys){if([string]$name -like 'TUNNEL_*'){$environment[[string]$name]=$null}}
    $arguments=@('tunnel','--config',$config,'--no-autoupdate','--protocol','http2','--url',"https://${BindAddress}:$HttpsPort",'--origin-ca-pool',"$State/TLS/ca.crt",'--origin-server-name',$BindAddress,'--logfile',$log)
    $clock=[Diagnostics.Stopwatch]::StartNew()
    $script:TunnelProcess=(Start-ConsoleProcess $Cloudflared ([string[]]$arguments) $State $environment)
    Write-PrivateJson (Join-Path $State 'tunnel-process.json') @{pid=$TunnelProcess.Id;started=$TunnelProcess.StartTime.ToUniversalTime().Ticks.ToString();path=$Cloudflared;sha256=(Get-FileHash -LiteralPath $Cloudflared -Algorithm SHA256).Hash;groupCreated=$true}
    while ($clock.Elapsed.TotalSeconds -lt 45) {
        if ($TunnelProcess.HasExited) { throw '本次隧道在分配域名前退出。' }
        if(Test-Path -LiteralPath $log){
            $text=(Get-Content -LiteralPath $log -Tail 80)-join "`n"
            $match=[regex]::Match($text,'https://[a-z0-9-]+\.trycloudflare\.com')
            if ($match.Success) { return [pscustomobject]@{url=$match.Value;log=$log;clock=$clock} }
        }
        Update-DeploymentProgress
        Start-Sleep -Milliseconds 250
    }
    throw '本次45秒内没有取得Quick HTTPS地址，回收本次进程。'
}
# 注册完成前避免查询临时域名，防止过早请求命中 DNS 否定缓存。
function Wait-QuickTunnelRegistration($Attempt) {
    Write-QuickDiagnostic '临时域名已分配，正在等待 cloudflared 注册连接。'
    do {
        if ($TunnelProcess.HasExited) { throw '本次隧道在注册前退出。' }
        if (Select-String -LiteralPath $Attempt.log -Pattern '\bINF Registered tunnel connection\b' -CaseSensitive -Quiet) { return }
        if ($Attempt.clock.Elapsed.TotalSeconds -ge 45) { break }
        Update-DeploymentProgress
        Start-Sleep -Milliseconds 250
    } while ($true)
    throw '本次隧道启动后 45 秒内未注册连接。'
}
# Stop only the original tunnel process group after PID/start/tool SHA revalidation.
function Stop-Tunnel {
    $file=Join-Path $State 'tunnel-process.json'
    if(!(Test-Path -LiteralPath $file)){return}
    $receipt=Get-Content -LiteralPath $file -Raw|ConvertFrom-Json
    $process=Get-Process -Id $receipt.pid -ErrorAction SilentlyContinue
    if(!$process){return}
    try{Stop-OwnedGroup $process $receipt}finally{$process.Dispose()}
}
# Generate cards only for the selected network address, after strict health verification.
function Test-AccessQR {
    return ($Mode -eq 'server' -or $AccessMode -eq 'lan' -or
        ($AccessMode -eq 'quick' -and $script:PublicURL -cne "https://127.0.0.1:$HttpsPort"))
}
function Test-AccessQRPage {
    if (!$script:QrPage -or !(Test-AccessQR)) { return $false }
    try {
        Assert-PlainPath $script:QrPage
        return (Test-Path -LiteralPath $script:QrPage -PathType Leaf)
    } catch { return $false }
}
function Write-AccessQRPath {
    if (Test-AccessQRPage) { Write-Host "网页二维码：$script:QrPage" }
}
function Initialize-QrEncoder {
    if ($script:QrBinary -and (Test-Path -LiteralPath $script:QrBinary -PathType Leaf)) { return }
    $source = Join-Path $Repo '部署/公共组件/地址二维码'
    $binary = Join-Path $State 'Tools/access-qr.exe'
    Invoke-Tool $Go @('-C',$source,'build','-mod=readonly','-o',$binary,'.') @{GOTOOLCHAIN='local';GOWORK='off'}
    $script:QrBinary = $binary
}
# 网页二维码供离线展示，首次验证器仍使用专门的终端流程。
function New-AccessQR {
    if (!(Test-AccessQR) -or (Test-AccessQRPage)) { return }
    try {
        Initialize-QrEncoder
        $output = Join-Path $State 'AccessQR'
        Assert-PlainPath $output
        Protect-Directory $output
        if (Test-Path -LiteralPath (Join-Path $output 'index.html')) {
            $output = Join-Path $output ('run-' + [Guid]::NewGuid().ToString('N'))
            Protect-Directory $output
        }
        $script:QrPage = Join-Path $output 'index.html'
        $entries = @('--entry',('项目官网|'+$script:PublicURL+'/website/'),
            '--entry',('后端管理|'+$script:PublicURL+'/admin/'),
            '--entry',('用户端|'+$script:PublicURL+'/'))
        $null = Invoke-Tool $QrBinary (@('--output-dir',$output,'--title','JobsIM 访问入口','--matrix-only') + $entries) -CaptureUtf8
        if (!(Test-AccessQRPage)) { throw '未找到本轮网页二维码。' }
    } catch {
        Expire-AccessQR
        Write-Host '网页二维码未能生成，可使用完整网址。'
    }
}
# 只有本次通过公网及网页验证的临时域名可以在部署结果中显示终端码。
function Test-QuickAccessQROrigin([string]$Origin) {
    return $Mode -eq 'local' -and $AccessMode -eq 'quick' -and $Origin -ceq $script:PublicURL -and
        $Origin -cmatch '\Ahttps://[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.trycloudflare\.com\z'
}
# 局域网二维码仅接受本轮选定的私有 IPv4 和网关端口。
function Test-LanAccessQROrigin([string]$Origin) {
    return $Mode -eq 'local' -and $AccessMode -eq 'lan' -and $Origin -ceq $script:PublicURL -and
        $Origin -ceq "https://${BindAddress}:$HttpsPort" -and
        $BindAddress -cmatch '\A(?:10\.[0-9]{1,3}|172\.(?:1[6-9]|2[0-9]|3[01])|192\.168)(?:\.[0-9]{1,3}){2}\z'
}
function Get-AccessQRWindow {
    if (!(Test-JobsEnterChoiceColor) -or !$Host.UI.SupportsVirtualTerminal -or $PSStyle.OutputRendering -eq 'PlainText') { return }
    return $Host.UI.RawUI.WindowSize
}
# 将二维码矩阵直接写入支持颜色的交互终端，失败时保留可复制的网址和扫码页。
function Write-AccessQR([string]$Url) {
    if (!(Test-QuickAccessQROrigin $script:VerifiedQuickQROrigin) -and !(Test-LanAccessQROrigin $script:VerifiedLanQROrigin)) { return }
    try {
        $window = Get-AccessQRWindow
        if (!$window) {
            if (Test-InteractiveDeploymentConsole) { Write-Host '终端未启用彩色显示，可使用网页二维码或上述网址。' }
            return
        }
        if (!$script:QrBinary) { throw '终端二维码编码器不可用' }
        if ($window.Width -le 0 -or $window.Height -le 0) { throw '未读到当前终端的行列数' }
        $arguments = @('--terminal-entry',$Url,'--terminal-width',[string]$window.Width,'--terminal-height',[string]$window.Height,'--ansi')
        $rendered = Invoke-Capture $script:QrBinary $arguments 5 -CaptureUtf8
        if ($rendered.code -ne 0 -or !$rendered.text) { throw '终端尺寸不足或二维码绘制失败' }
        if ($IsWindows) {
            # WriteConsoleW preserves QR block glyphs across Windows console code pages.
            [JobsIMOwnedConsole]::WriteVirtualTerminal(($rendered.text -replace '\r?\n', ([Environment]::NewLine)))
        } else {
            [Console]::Write($rendered.text)
        }
    } catch {
        Write-Host '终端二维码未能绘制，请使用网页二维码或上述网址。'
    }
}
# 变更与退出时保留原网页路径的失效提示，并撤下本轮生成的图片。
function Expire-AccessQR {
    $page = $script:QrPage
    $script:QrPage = ''
    if (!$QrBinary -or !$page) { return }
    $output = Split-Path $page -Parent
    try { Assert-PlainPath $output } catch { Write-Warning '旧二维码目录归属不明，保留以供核对。'; return }
    try { $null = Invoke-Tool $QrBinary @('--expire','--output-dir',$output) -CaptureUtf8 }
    catch { Write-Warning '旧二维码页标记失效失败。' }
    foreach ($name in @('01.png','01.svg','02.png','02.svg','03.png','03.svg')) {
        $image = Join-Path $output $name
        try {
            Assert-PlainPath $image
            if (Test-Path -LiteralPath $image -PathType Leaf) { [IO.File]::Delete($image) }
        } catch { Write-Warning '旧二维码图片未能撤下。' }
    }
}
function Open-AccessQRPage {
    if (!(Test-AccessQRPage)) { Write-Host '网页二维码暂不可用，请使用部署结果中的网址。'; return }
    if (![Environment]::UserInteractive) { Write-Host '当前无桌面浏览器，可手动打开部署结果中的网页二维码文件。'; return }
    try { Start-Process -FilePath $script:QrPage -ErrorAction Stop }
    catch { Write-Host '浏览器未能打开网页二维码，可手动打开该文件。' }
}
# Verify and print the actual pages for this deployment after Web assets are published.
function Write-PublishedWebEntries([switch]$Quiet) {
    $arguments=@('--disable','--proto','=https','--fail','--silent','--show-error','--max-time','5','--output','NUL')
    $trust = @{}
    if ($AccessMode -eq 'quick') {
        $trust = @{CURL_CA_BUNDLE=$null; SSL_CERT_FILE=$null; SSL_CERT_DIR=$null}
    } else {
        $arguments+=@('--noproxy','*','--cacert',(Join-Path $State 'TLS/ca.crt'))+$script:HealthResolve
    }
    $entries=@(@{name='前端 Web';path='/'},@{name='后端管理';path='/admin/'},@{name='项目官网';path='/website/'})
    $probes=@('/website/earth.js','/website/JobsIMKits/','/website/JobsMobileDB/','/website/JobsIMKits/site.js',
        '/website/JobsMobileDB/Dist/main.js','/website/JobsMobileDB/Dist/layers.js')
    foreach ($path in @($entries.path) + $probes) {
        $format='%{http_code}'
        $expected='^200$'
        if ($path.EndsWith('.js', [StringComparison]::Ordinal)) {
            $format+=' %{content_type}'
            $expected='^200 (text|application)/javascript(\s*;.*)?$'
        }
        $status=Invoke-Tool $Curl ($arguments+@('--write-out',$format,($script:PublicURL+$path))) $trust -CaptureUtf8
        if ($status -notmatch $expected) { throw "Web 入口 HTTPS 验证失败：$path（HTTP $status）" }
    }
    foreach ($entry in $entries) {
        $line=$entry.name+'：'+$script:PublicURL+$entry.path
        if (!$Quiet -and !$script:DeferDeploymentResults -and $AccessMode -ne 'quick') { Write-DeploymentUrls $line -Style '1' }
        $line | Add-Content -LiteralPath (Join-Path $State 'Logs/frontend-build.log') -Encoding utf8
    }
}
# Use the Windows trust store and the actual address before launching the default browser.
function Test-WebsiteDesktopHttps([string]$Url) {
    if (!$Url.StartsWith('https://', [StringComparison]::OrdinalIgnoreCase)) { return $false }
    $handler=[Net.Http.HttpClientHandler]::new()
    $handler.AllowAutoRedirect=$false
    if ($Mode -eq 'local' -and $AccessMode -ne 'quick') { $handler.UseProxy=$false }
    $client=[Net.Http.HttpClient]::new($handler)
    $client.Timeout=[TimeSpan]::FromSeconds(5)
    try {
        $response=$client.GetAsync($Url, [Net.Http.HttpCompletionOption]::ResponseHeadersRead).GetAwaiter().GetResult()
        try { return [int]$response.StatusCode -eq 200 }
        finally { $response.Dispose() }
    } catch {
        return $false
    } finally {
        $client.Dispose()
    }
}
# Show the current deployment root and guide the user through the current-user trust store.
function Write-WebsiteTrustInstructions([string]$Url) {
    Write-DeploymentUrls ('页面尚未通过本机 HTTPS 信任检查。服务继续，访问地址：' + $Url)
    if ($Mode -eq 'local' -and $AccessMode -ne 'quick') {
        Write-Host ('请核对本实例公开根证书：' + (Join-Path $State 'TLS/ca.crt') + '（SHA256 ' + $script:CaFingerprint + '）')
        Write-Host '运行 certmgr.msc，在当前用户的「受信任的根证书颁发机构」导入核对过的公开 CA，再从运行菜单打开所需页面。'
    } else {
        Write-Host '请核对当前域名、连接及公有证书链，再从运行菜单打开所需页面。'
    }
}
# 管理员凭据由本实例的运维命令返回，仅保留到私有日志或本轮浏览器打开完成。
function Get-DeploymentAdmin([string]$Origin = '',[switch]$VerifyOnly) {
    $credentialFile = Join-Path $State 'Secrets/admin-bootstrap.json'
    $action = if ($VerifyOnly) { '--verify-deployment-admin-file' } else { '--ensure-deployment-admin-file' }
    $arguments = @($action,$credentialFile,'--deployment-mode','debug','--state-dir',(Join-Path $State 'Application'),'--internal-base-port',[string]$RolePort)
    if ($Origin) { $arguments += @('--admin-prefill-origin',$Origin) }
    $receipt = Invoke-Tool (Join-Path $State 'Bin/JobsIMd.exe') $arguments $script:BackendEnvironment -CaptureUtf8
    return ($receipt | ConvertFrom-Json -AsHashtable)
}
# 直接写交互控制台，避免凭据进入 PowerShell 信息流和 Transcript。
function Write-PrivateDeploymentConsoleText([string]$Text,[string]$Style,[ConsoleColor]$Color) {
    if ($Host.Name -cne 'ConsoleHost' -or [Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { return }
    if (!(Test-JobsEnterChoiceColor)) {
        [Console]::WriteLine($Text)
        return
    }
    $capability = $Host.UI.PSObject.Properties['SupportsVirtualTerminal']
    if ($null -ne $capability -and [bool]$capability.Value) {
        $escape = [string][char]27
        [Console]::WriteLine($escape + '[' + $Style + 'm' + $Text + $escape + '[0m')
    } else {
        $originalColor = [Console]::ForegroundColor
        try {
            [Console]::ForegroundColor = $Color
            [Console]::WriteLine($Text)
        } finally { [Console]::ForegroundColor = $originalColor }
    }
}
# 私有绑定资料由管道传给离线编码器，二维码直接写控制台。
function Show-AdminAuthenticatorQr([string]$Bootstrap) {
    if ($Host.Name -cne 'ConsoleHost' -or [Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { return $false }
    try {
        $window = $Host.UI.RawUI.WindowSize
        if ($window.Width -le 0 -or $window.Height -le 0) { return $false }
        Initialize-QrEncoder
        $arguments = @('--authenticator','--terminal-width',[string]$window.Width,'--terminal-height',[string]$window.Height)
        if ($Host.UI.SupportsVirtualTerminal -and $PSStyle.OutputRendering -ne 'PlainText' -and (Test-JobsEnterChoiceColor)) {
            $arguments += '--ansi'
        }
        $rendered = Invoke-Capture $script:QrBinary $arguments 5 -InputText $Bootstrap
        if ($rendered.code -ne 0 -or !$rendered.text.Trim()) { return $false }
        [Console]::WriteLine('管理员验证器绑定二维码（验证器 → ＋ → 扫描二维码）')
        [Console]::Write($rendered.text)
        return $true
    } catch { return $false }
}
function Read-PrivateDeploymentAdminBootstrap([Collections.IDictionary]$Admin,[string]$CredentialFile) {
    $username = [string]$Admin['username']
    $password = [string]$Admin['password']
    if ($Admin['status'] -cne 'ready' -or $username -cnotmatch '^[a-zA-Z0-9_.-]+$' -or
        ($password.Length -lt 15 -and $password -cnotmatch '^[A-Za-z0-9_-]{6}$') -or $password -match '[\x00-\x1f\x7f]') {
        throw '后台管理员收据无效。'
    }
    $null = Get-HostChatPrivateFileIdentity $CredentialFile 4096
    $bootstrap = [IO.File]::ReadAllText($CredentialFile) | ConvertFrom-Json -AsHashtable
    if ($bootstrap['deploymentId'] -cne $script:ExpectedDeploymentId -or
        $bootstrap['username'] -cne $username -or $bootstrap['password'] -cne $password -or
        $bootstrap['totpSecret'] -cnotmatch '^[A-Z2-7]{32}$' -or
        $bootstrap['operationId'] -cnotmatch '^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$') {
        throw '后台管理员私有资料与本轮收据不符。'
    }
    return ([ordered]@{
        deploymentId=$bootstrap['deploymentId']; username=$username; password=$password
        totpSecret=$bootstrap['totpSecret']; operationId=$bootstrap['operationId']
    } | ConvertTo-Json)
}
# Prepare the first production account through the local instance's owner-bound operator setup.
function Get-ProductionAdminSetup {
    if ($script:ProductionAdminSetup -and $script:ProductionAdminSetup.Origin -ceq $script:PublicURL -and
        $script:ProductionAdminSetup.Expires -gt [DateTimeOffset]::UtcNow) {
        return $script:ProductionAdminSetup.Receipt
    }
    $arguments=@('--prepare-production-admin','--production-admin-origin',$script:PublicURL,
        '--state-dir',(Join-Path $State 'Application'),'--internal-base-port',[string]$RolePort)
    $json=Invoke-Tool (Join-Path $State 'Bin/JobsIMd.exe') $arguments $script:BackendEnvironment -CaptureUtf8
    $receipt=$json | ConvertFrom-Json -AsHashtable
    $script:ProductionAdminSetup=@{Origin=$script:PublicURL; Expires=[DateTimeOffset]::UtcNow.AddMinutes(25); Receipt=$receipt}
    return $receipt
}
function Write-ProductionAdminEnrollment {
    if (!(Test-InteractiveDeploymentConsole)) {
        Write-Host '首次生产管理员请从本机交互部署终端进入设置。'
        return
    }
    $setup=Get-ProductionAdminSetup
    if ($setup['status'] -ceq 'configured') { return }
    if ($setup['status'] -cne 'setup-required' -or
        [string]$setup['totpSecret'] -cnotmatch '^[A-Z2-7]{32}$' -or
        [string]$setup['username'] -cnotmatch '^[A-Za-z0-9_.-]{3,32}$') {
        throw '首次生产管理员设置收据无效。'
    }
    # Pass only the enrollment fields to the private terminal encoder via stdin.
    $binding=@{username=$setup['username'];totpSecret=$setup['totpSecret']} | ConvertTo-Json -Compress
    Write-JobsEnterChoiceText '生产环境首次管理员验证器绑定'
    if ($setup.Contains('emailDelivery') -and !$setup['emailDelivery']) {
        Write-Host '首次设置需要邮箱验证码。请配置 JOBS_IM_CONTACT_BINDING_DELIVERY_FILE 后重新启动生产部署。'
    }
    if (!(Show-AdminAuthenticatorQr $binding)) {
        Write-Host '验证器二维码未能显示，请放大终端并选择重新显示首次管理员绑定码。'
    }
    Write-PrivateDeploymentConsoleText ('手动绑定密钥：'+$setup['totpSecret']) '1;32' Green
    Write-Host '用 Google Authenticator 等验证器扫码，或选择「输入设置密钥」并选择「基于时间」。'
    Write-Host '在浏览器首次设置页输入验证器当前显示的 6 位动态码。'
}
# 维持实例本机管理员初始化，只向部署机的调试交互控制台交付凭据。
function Write-DebugAdminCredentials {
    if ($Mode -ne 'local' -or $script:DebugAdminCredentialsOrigin -ceq $script:PublicURL) { return }
    $admin=Get-DeploymentAdmin
    if (!(Test-InteractiveDeploymentConsole)) { return }
    if ($AccessMode -notin @('lan','loopback') -and !(Test-QuickAccessQROrigin $script:VerifiedQuickQROrigin)) { return }
    Clear-DeploymentProgress
    switch -CaseSensitive ($admin['status']) {
        'ready' {
            $credentialFile=Join-Path $State 'Secrets/admin-bootstrap.json'
            $null=Read-PrivateDeploymentAdminBootstrap $admin $credentialFile
            $lines="管理员账户：$($admin['username'])`r`n管理员密码：$($admin['password'])"
            Write-PrivateDeploymentConsoleText $lines '1;31' Red
            $script:DebugAdminCredentialsOrigin = $script:PublicURL
        }
        { $_ -in @('managed-elsewhere','credentials-changed') } {
            Write-Host '本实例已有其他管理员凭据，请用当前账号和密码登录。'
        }
        default { throw '后台管理员核对未完成。' }
    }
}
# Open only a known route. Private fragments require trust at the active origin.
function Open-WebEntry([string]$Path) {
    if ($Path -cnotin @('/','/admin/','/website/') -or !$script:PublicURL.StartsWith('https://')) { return }
    $url=$script:PublicURL+$Path
    if ($Path -cin @('/website/','/admin/') -and !(Test-WebsiteDesktopHttps $url)) {
        Write-WebsiteTrustInstructions $url
        if ($Path -ceq '/admin/' -and $Mode -eq 'local') {
            Write-Host '信任证书后，请在运行菜单重新选「后端管理页面」，以填充调试账号和密码。'
        }
    } elseif ($Path -ceq '/admin/') {
        try {
            if ($Mode -eq 'local') {
                $admin=Get-DeploymentAdmin $script:PublicURL -VerifyOnly
                $token=[string]$admin['prefillToken']
                if ($admin['status'] -ceq 'ready' -and $token -cmatch '^[A-Za-z0-9_-]{43}$') {
                    Start-Process ($url+'#jobsim-admin='+$token) -ErrorAction Stop
                    return
                }
            } else {
                $setup=Get-ProductionAdminSetup
                $token=[string]$setup['setupToken']
                if ($setup['status'] -ceq 'setup-required' -and $token -cmatch '^[A-Za-z0-9_-]{40,128}$') {
                    Start-Process ($url+'#jobsim-setup='+$token) -ErrorAction Stop
                    return
                }
            }
        } catch {
            # Browser errors may include the private fragment.
        }
        if ($Mode -eq 'local') {
            Write-Host '未能为本次打开填充调试凭据。可从运行菜单重试，或使用当前管理员账号和密码。'
        }
    }
    try { Start-Process $url -ErrorAction Stop } catch { Write-DeploymentUrls ('浏览器打开失败，请复制：'+$url) }
}
function Test-InteractiveDeploymentConsole {
    return $Host.Name -ceq 'ConsoleHost' -and ![Console]::IsInputRedirected -and ![Console]::IsOutputRedirected
}
function Get-PublicDeploymentNetwork {
    $endpoint='https://ipwho.is/?fields=success,ip,region,city&lang=zh-CN'
    try {
        $probe=Invoke-Capture $Curl @('--disable','--proto','=https','--fail','--silent','--max-time','5',$endpoint) 6
        if ($probe.code -ne 0) { return }
        $data=$probe.text | ConvertFrom-Json -AsHashtable
        $address=$null
        if ($data['success'] -ne $true -or ![Net.IPAddress]::TryParse([string]$data['ip'],[ref]$address)) { return }
        $location=@($data['region'],$data['city']) | Where-Object { $_ -and $_ -notmatch '[\x00-\x1f\x7f]' -and $_.Length -le 100 } | Select-Object -Unique
        return @{Address=$address.ToString(); Location=$location -join '·'}
    } catch { return }
}
# 结果入口按官网、后台、用户端顺序显示，各自只输出一次标题和网址。
function Write-AccessSummaryCards {
    New-AccessQR
    $entries=[ordered]@{'项目官网'='/website/'; '后端管理'='/admin/'; '用户端'='/'}
    foreach ($entry in $entries.GetEnumerator()) {
        Write-JobsEnterChoiceText "━━━━━━━━━━ $($entry.Key) ━━━━━━━━━━"
        $url = $script:PublicURL+$entry.Value
        Write-DeploymentUrls $url -Style '1'
        Write-AccessQR $url
        if ($entry.Value -ceq '/admin/' -and $Mode -eq 'local') {
            try { Write-DebugAdminCredentials }
            catch { Write-Warning '本轮调试管理员资料暂不可用。请核对实例日志。' }
        }
    }
    Write-DeploymentUrls "JobsIMKits 官网：$script:PublicURL/website/JobsIMKits/"
    Write-DeploymentUrls "JobsMobileDB 官网：$script:PublicURL/website/JobsMobileDB/"
    Write-AccessQRPath
}
function Write-FinalDeploymentResults {
    if ($script:DeploymentResultPrinted) { return }
    $script:DeploymentResultPrinted=$true
    $lanGateway=if ($Mode -eq 'local') { "https://${BindAddress}:$HttpsPort" } else { $script:PublicURL }
    $public=Get-PublicDeploymentNetwork
    $local=@([Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces() |
        Where-Object OperationalStatus -eq Up | ForEach-Object { $_.GetIPProperties().UnicastAddresses } |
        ForEach-Object Address | Where-Object { ![Net.IPAddress]::IsLoopback($_) -and !$_.IsIPv6LinkLocal } |
        ForEach-Object ToString | Sort-Object -Unique)
    $summary=[ordered]@{
        '部署设备'=('{0} · {1}' -f [Environment]::MachineName,[Runtime.InteropServices.RuntimeInformation]::OSArchitecture)
        '操作系统'=[Runtime.InteropServices.RuntimeInformation]::OSDescription
        '本机内网 IP'=if ($local.Count) { $local -join '、' } else { '未检测到' }
        '公网出口 IP'=if ($public) { $public.Address } else { '查询未成功' }
        '公网 IP 地理位置'=if ($public -and $public.Location) { $public.Location } else { '暂无可用信息' }
        '部署时间'=('{0} · {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'),[TimeZoneInfo]::Local.Id)
        '部署模式'=if ($Mode -eq 'server') { '正式生产环境' } else { '调试模式' }
        'Cloudflare Tunnel'=if ($AccessMode -eq 'quick') { '已选用 · 临时公网域名已就绪' }
            elseif ($script:QuickRequested) { '已选用 · 本轮已退回局域网' } else { '未选用' }
    }
    foreach ($key in $script:DeploymentResultValues.Keys) { $summary[$key]=$script:DeploymentResultValues[$key] }
    $summary['deploymentId']=$script:ExpectedDeploymentId
    $summary['CA SHA256']=$script:CaFingerprint
    $summary['公开连接描述']=Join-Path $State 'connection.json'
    if ($lanGateway.TrimEnd('/') -cne $script:PublicURL.TrimEnd('/')) { $summary['JobsIM HTTPS 网关']=$lanGateway }
    $summary['前端构建收据']=Join-Path $State 'frontend-build.json'
    if ($Mode -eq 'local') {
        $summary['调试公开 CA']=Join-Path $State 'TLS/ca.crt'
        if (Test-LanHandoffDownloads) {
            $summary['公开 CA 证书下载']=$lanGateway+'/api/deployment/ca.crt'
            $summary['局域网部署地址下载']=$lanGateway+'/api/deployment/connection.json'
        }
    }
    Write-JobsEnterChoiceText '━━━━━━━━━━ 部署结果 ━━━━━━━━━━'
    foreach ($row in $summary.GetEnumerator()) {
        $style=if ($row.Key -in @('部署模式','Cloudflare Tunnel')) { '1;31' } else { '' }
        Write-DeploymentUrls ('{0}  │  {1}' -f $row.Key,$row.Value) -Style $style
    }
    Write-AccessSummaryCards
    if ($Mode -eq 'server') {
        try { Write-ProductionAdminEnrollment }
        catch { Write-Warning '首次管理员资料暂不可用。请核对实例日志与邮件投递配置，再从运行菜单尝试。' }
    }
}
# 让系统命令提示符拥有独立控制台，部署窗口继续处理运行菜单。
function Start-InstanceCliWindow([hashtable]$Environment) {
    [JobsIMOwnedConsole]::StartCli($Environment)
}
# 仅把当前实例的公开连接参数和工具路径交给客户端。
function Open-InstanceCLI {
    try {
        Assert-DiskBudget $State 0 6>$null
        if ([IO.Path]::GetExtension($Go) -ine '.exe') { throw 'CLI 需要原生 Go 工具。' }
        $environment=@{
            JOBS_IM_CLI_GO=[IO.Path]::GetFullPath($Go)
            JOBS_IM_CLI_SOURCE=Join-Path $Repo '代码/项目代码/项目代码/CLI'
            JOBS_IM_CLI_SERVER=$script:PublicURL
            GOTOOLCHAIN='local'
            GOWORK='off'
        }
        if ($Mode -eq 'local' -and $AccessMode -ne 'quick') {
            $environment.JOBS_IM_CLI_CA=Join-Path $State 'TLS/ca.crt'
        }
        if ($script:FzfExecutable -and [IO.Path]::GetExtension($script:FzfExecutable) -ieq '.exe' -and
            (Test-Path -LiteralPath $script:FzfExecutable -PathType Leaf)) {
            $environment.JOBS_IM_CLI_FZF=(Get-Item -LiteralPath $script:FzfExecutable).FullName
        }
        foreach ($value in $environment.Values) {
            if (!$value -or $value -match '["\x00\r\n]') { throw 'CLI 参数无效。' }
        }
        Start-InstanceCliWindow $environment
    } catch {
        Write-Host '无法打开 JobsIM CLI。请检查 Windows 桌面会话、cmd.exe、Go 和磁盘空间，再从运行菜单重试。'
    }
}
function Invoke-MobileDeploymentTool([ValidateSet('prepare','send','clear')][string]$Operation,[string]$Target) {
    $helper=Join-Path $Repo '部署/公共组件/移动端联调/mobile.mjs'
    Assert-PlainPath $helper
    $arguments=@($helper,$Operation,$Repo,$State)
    if ($Operation -eq 'clear') {
        Initialize-ToolArchitecture
        $executable=Find-InstalledHostChatTool 'node' ''
    } else {
        $executable=$Node
        $arguments+=$Target
    }
    $seconds=if ($Operation -eq 'send') { 120 } else { 15 }
    $result=Invoke-Capture $executable $arguments $seconds -CaptureUtf8
    if ($result.text.Trim()) { Write-Host $result.text.Trim() }
    if ($result.code -ne 0) { throw "移动端资料处理失败，退出码 $($result.code)。" }
}
function Publish-MobileDeployment {
    if ($Action -ne 'run') { return }
    if ($Mode -eq 'local' -and $AccessMode -in @('lan','quick')) {
        $target="https://${BindAddress}:$HttpsPort"
    } elseif ($Mode -eq 'server') {
        $target='online'
    } else { return }
    try { Invoke-MobileDeploymentTool prepare $target }
    catch {
        Write-Warning '移动端构建资料未就绪，请核对本期目录权限、部署收据和证书。可从运行菜单手动传输公开资料。'
        return
    }
    Write-Host '移动端构建资料已就绪，可手动运行 iOS、Android 或鸿蒙任一端。'
    if ($Mode -eq 'local') {
        Write-Host 'iOS 可手动导入本轮地址和 CA。Android 核对指纹后勾选信任。鸿蒙核对实例 ID 和证书 PEM，填写完整 SHA256 指纹。'
        try { Invoke-MobileDeploymentTool send all }
        catch { Write-Warning '设备直传未完成，仍可手动传输本轮公开文件。' }
    }
}
function Send-MobileDeploymentFiles {
    $choice=Select-KeyboardChoice @('ios|iOS','android|Android','harmony|鸿蒙') '选择手机平台，按左方向键返回上一层' -AllowBack
    if ($choice -in @('back','cancel','recover-tunnel')) { return $choice }
    if ($choice -in @('android','harmony')) {
        try { Invoke-MobileDeploymentTool send $choice; return }
        catch { Write-Warning '设备直传未完成，可手动传输下列公开文件。' }
    }
    $files=if ($Mode -eq 'local') { Get-LanHandoffFile; Join-Path $State 'TLS/ca.crt' } else { Join-Path $State 'connection.json' }
    foreach ($file in $files) {
        Assert-PlainPath $file
        if (!(Test-Path -LiteralPath $file -PathType Leaf)) {
            Write-Host '本轮移动端公开交接文件暂不可用。'
            return
        }
    }
    Write-Host '手动传输下列文件，打开 JobsIM 后在「服务器连接」导入本轮资料。'
    $files | ForEach-Object { Write-Host $_ }
}
function Invoke-OtherDeploymentMenu {
    $items=@('stop|停止本轮服务并保留资料','diagnose|查看穿透诊断','mobile|重新发送移动端联调文件')
    if ($Mode -eq 'server') { $items+='admin-qr|显示首次管理员验证器绑定二维码' }
    if ($Mode -eq 'local' -and $AccessMode -eq 'lan') {
        $items+='retry|尝试或重试 Cloudflare Tunnel'
        if (Test-NgrokCaShareAvailable) { $items+='share-ca|临时分享公开 CA（ngrok）' }
    }
    while ($true) {
        $choice=Select-KeyboardChoice $items '其他 · 按左方向键返回上一层' -AllowBack
        switch ($choice) {
            'mobile' {
                $mobile=Send-MobileDeploymentFiles
                if ($mobile -eq 'recover-tunnel') { return $mobile }
            }
            'admin-qr' { Write-ProductionAdminEnrollment; return 'pause' }
            'retry' {
                if (Try-EnableQuick) { return 'pause' }
                return
            }
            'share-ca' {
                try { Request-NgrokCaShare }
                catch { Write-Host '临时 CA 分享未启用，可继续使用本轮局域网文件。' }
                return
            }
            'diagnose' {
                $path=Join-Path $State 'Logs/quick-diagnostics.log'
                if (Test-Path -LiteralPath $path -PathType Leaf) { Get-Content -LiteralPath $path -Tail 25 | ForEach-Object { Write-Host $_ } }
                else { Write-Host '本轮暂无 Cloudflare Tunnel 诊断记录。' }
                Write-Host "本轮脱敏部署诊断：$path"
                return 'pause'
            }
            default { return $choice }
        }
    }
}
function Read-DeploymentMenuKey {
    if ([Console]::KeyAvailable) { return [Console]::ReadKey($true).Key }
}
# Poll service and tunnel liveness while preserving the active origin for each menu action.
function Wait-InstanceSession($Server,[switch]$ConfirmFirstOpen) {
    $script:ActiveBackend=$Server
    $interactive=Test-InteractiveDeploymentConsole
    $firstOpen=$interactive -and $ConfirmFirstOpen
    $show=$interactive -and !$firstOpen
    if ($firstOpen) { Write-JobsEnterChoiceText '按回车打开项目官网与后端管理，再进入运行菜单。' }
    while ($script:ActiveBackend -and !$script:ActiveBackend.HasExited) {
        if ($script:TunnelProcess -and $script:TunnelProcess.HasExited) { Recover-TunnelToLocal '本次隧道晚退' }
        if (!$show -and $interactive) {
            $key=Read-DeploymentMenuKey
            if ($key -eq [ConsoleKey]::Enter -or (!$firstOpen -and $key -eq [ConsoleKey]::O)) {
                if ($firstOpen) {
                    Open-WebEntry '/website/'
                    Open-WebEntry '/admin/'
                    $firstOpen=$false
                }
                $show=$true
            }
        }
        if ($show) {
            $items=@('result|返回部署结果','website|项目官网','admin|后端管理','public|浏览器 Web 用户端','cli|CLI 终端 / 命令行用户端')
            if (Test-AccessQRPage) { $items+='qr|打开网页二维码' }
            $items+='other|其他'
            $choice=Select-KeyboardChoice $items '↑/↓ 选择，回车打开或运行，Esc 返回部署结果' -KeyboardOnly
            if ($choice -eq 'other') { $choice=Invoke-OtherDeploymentMenu }
            switch ($choice) {
                'public' { Open-WebEntry '/' }
                'admin' { Open-WebEntry '/admin/' }
                'website' { Open-WebEntry '/website/' }
                'cli' { Open-InstanceCLI }
                'qr' { Open-AccessQRPage }
                'recover-tunnel' { Recover-TunnelToLocal '菜单期间隧道退出' }
                'stop' { return }
                { $_ -in @('result','cancel','pause') } {
                    Write-JobsEnterChoiceText '服务运行中。按回车重新打开运行菜单。'
                    $show=$false
                }
            }
        }
        Start-Sleep -Milliseconds 200
    }
    if ($script:ActiveBackend -and $script:ActiveBackend.ExitCode -ne 0) { throw '本次后端异常退出，保留数据与原始日志。' }
}
# Rebind only the owned Go process to the actual active origin; instance data and NATS remain untouched.
function Switch-BackendOrigin([string]$Origin,[string]$Access) {
    $script:VerifiedQuickQROrigin = ''
    $script:VerifiedLanQROrigin = ''
    Stop-Backend
    Clear-NgrokCaShareFiles
    $script:PublicURL=$Origin;$script:AccessMode=$Access
    $script:BackendEnvironment.JOBS_IM_PUBLIC_URL=$Origin
    $script:ActiveBackend=Start-BackendProcess $script:BackendArguments $script:BackendEnvironment
    $probeOrigin=if ($Access -eq 'quick') { "https://${BindAddress}:$HttpsPort" } else { $Origin }
    Wait-BackendReady $script:ActiveBackend $probeOrigin
}
# Verify both LAN downloads against the instance CA even while the public origin is active.
function Test-LanHandoffDownloads {
    $handoff = Get-LanHandoffFile
    try {
        Assert-PlainPath $handoff
        if (!(Test-Path -LiteralPath $handoff -PathType Leaf)) { return $false }
        $origin = "https://${BindAddress}:$HttpsPort"
        foreach ($name in @('connection.json','ca.crt')) {
            $arguments = @('--disable','--proto','=https','--fail','--silent','--show-error','--noproxy','*','--max-time','5','--cacert',(Join-Path $State 'TLS/ca.crt'))
            $result = Invoke-Capture $Curl ($arguments + @("$origin/api/deployment/$name")) 6
            if ($result.code -ne 0) { return $false }
        }
        return $true
    } catch { return $false }
}
# Remove only the files and empty directory for this LAN run after its gateway has stopped.
function Remove-LanHandoff {
    $handoff = Get-LanHandoffFile
    $directory = Split-Path $handoff -Parent
    if (!(Test-Path -LiteralPath $directory)) { return }
    Assert-PlainPath $handoff
    Assert-PlainPath ($handoff + '.tmp')
    [IO.File]::Delete($handoff)
    [IO.File]::Delete($handoff + '.tmp')
    Clear-NgrokCaShareFiles
    [IO.Directory]::Delete($directory,$false)
    $script:LanHandoffDirectory = ''
}
# Public connection and QR publication happens only after strict bootstrap and matching deployment identity.
function Publish-CurrentConnection {
    param([switch]$SkipQR,[switch]$HostChat,[string]$VerifiedQuickOrigin)
    $script:VerifiedQuickQROrigin = ''
    $script:VerifiedLanQROrigin = ''
    $lanQROrigin = Test-LanAccessQROrigin $script:PublicURL
    $bootstrap=Get-Content -LiteralPath (Join-Path $State 'bootstrap.json') -Raw|ConvertFrom-Json
    if($bootstrap.deploymentId -cne $script:ExpectedDeploymentId){throw '当前入口部署身份不一致，未发布连接描述。'}
    if (!$SkipQR) { Write-PublishedWebEntries -Quiet:$lanQROrigin }
    Expire-AccessQR
    $descriptor = Join-Path $State 'connection.json'
    Write-PrivateJson $descriptor (New-ConnectionDescriptor $bootstrap $script:CaFingerprint)
    $downloadReady = $false
    if ($Mode -eq 'local' -and $AccessMode -in @('lan','quick')) {
        if ($AccessMode -eq 'lan') { Write-PrivateJson (Get-LanHandoffFile) (New-ConnectionDescriptor $bootstrap $script:CaFingerprint) }
        $downloadReady = Test-LanHandoffDownloads
    }
    if (!$SkipQR) {
        if (Test-QuickAccessQROrigin $VerifiedQuickOrigin) { $script:VerifiedQuickQROrigin = $VerifiedQuickOrigin }
        if ($lanQROrigin) { $script:VerifiedLanQROrigin = $script:PublicURL }
        if (!$script:DeferDeploymentResults -or $script:DeploymentResultPrinted) {
            if ($script:VerifiedQuickQROrigin -or $script:VerifiedLanQROrigin) {
                Write-AccessSummaryCards
            } else {
                New-AccessQR
                Write-AccessQRPath
            }
        }
    }
    if (!$script:DeferDeploymentResults) {
        Write-DeploymentUrls ('当前用户/API origin：'+$script:PublicURL)
        Write-Host ('公开连接描述：'+$descriptor)
        if (!$HostChat) { Write-PhoneSetup -DownloadReady:$downloadReady }
    }
}
function Test-NgrokCaShareAvailable {
    return [bool]($env:NGROK_AUTHTOKEN -and (Get-Command ngrok -CommandType Application -ErrorAction SilentlyContinue))
}

# Retire certificate sharing consent while retaining this session's LAN descriptor.
function Clear-NgrokCaShareFiles {
    if (!$script:LanHandoffDirectory) { return }
    Assert-PlainPath $script:LanHandoffDirectory
    foreach ($name in @('phone-ca-ngrok-url','phone-ca-ngrok-request','phone-ca-ngrok-request.tmp')) {
        $path = Join-Path $script:LanHandoffDirectory $name
        Assert-PlainPath $path
        [IO.File]::Delete($path)
    }
    $script:NgrokCaRequested = $false
}

# The already running gateway starts certificate-only publication after explicit approval.
function Request-NgrokCaShare {
    if ($Mode -ne 'local' -or $AccessMode -ne 'lan') { return }
    if (!(Test-NgrokCaShareAvailable) -or $script:LanHandoffDirectory -cne (Split-Path (Get-LanHandoffFile) -Parent)) { return }
    if (!$script:NgrokCaRequested) {
        $choice = Select-KeyboardChoice @(
            'cancel|取消分享',
            'publish|明确允许临时分享本轮公开 CA'
        ) '仅公开本轮 CA 证书，最长 10 分钟。取得链接的人可下载。'
        if ($choice -ne 'publish') { return }
        $request = Join-Path $script:LanHandoffDirectory 'phone-ca-ngrok-request'
        $temporary = $request + '.tmp'
        Assert-PlainPath $request
        Assert-PlainPath $temporary
        $marker = [Text.Encoding]::UTF8.GetBytes("share-ca-v1" + [char]10)
        $stream = [IO.File]::Open($temporary, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
        try {
            try { $stream.Write($marker, 0, $marker.Length) }
            finally { $stream.Dispose() }
            [IO.File]::Move($temporary, $request, $false)
        }
        finally { [IO.File]::Delete($temporary) }
        $script:NgrokCaRequested = $true
    }
    Show-NgrokCaShare
}

# Only show the URL written after the gateway verifies the public certificate bytes.
function Show-NgrokCaShare {
    $result=Join-Path (Split-Path (Get-LanHandoffFile) -Parent) 'phone-ca-ngrok-url'
    $log=Join-Path $State 'Logs/phone-setup.log'
    if ($script:NgrokCaRequested) {
        Write-Host '正在等待核验 ngrok 公开 CA 地址，局域网交付已可用。'
        for ($attempt=0; $attempt -lt 45; $attempt++) {
            if ($script:ActiveBackend -and $ActiveBackend.HasExited) { break }
            if (Test-Path -LiteralPath $result -PathType Leaf) {
                Assert-PlainPath $result
                $url=(Get-Content -LiteralPath $result -Raw).Trim()
                if ($url -cmatch '^https://[A-Za-z0-9][A-Za-z0-9.-]*/ca[.]crt$') {
                    $line="ngrok 公开 CA（最长 10 分钟）：$url"
                    Write-JobsEnterChoiceText $line
                    $line | Add-Content -LiteralPath $log -Encoding utf8
                    Write-Host '导入前与本终端显示的完整 SHA256 核对。'
                    return
                }
                break
            }
            Wait-DeploymentRetry 1
        }
    }
    $line="ngrok 公开 CA 尚未就绪，可继续使用局域网或设备文件交付。如稍后验真，地址写入 $result"
    Write-Host $line
    $line | Add-Content -LiteralPath $log -Encoding utf8
}
# Show the current import file in mobile-reachable modes, with separate LAN trust steps.
function Write-PhoneSetup {
    param([switch]$DownloadReady)
    if (!(Test-AccessQR)) { return }
    $lan = $Mode -eq 'local' -and $AccessMode -in @('lan','quick')
    $title = if ($lan) { 'iOS、Android、鸿蒙真机设置（手机和本机接入同一 Wi-Fi）' } else { 'iOS、Android、鸿蒙设置（服务器部署）' }
    $descriptor = Join-Path $State 'connection.json'
    $phoneOrigin = $script:PublicURL
    if ($lan) {
        $phoneOrigin = "https://${BindAddress}:$HttpsPort"
        $descriptor = Get-LanHandoffFile
    }
    $instructions = @(
        "把这份公开连接描述传到手机的「文件」：$descriptor"
        '在 JobsIM 登录设置的「服务器连接」选择「导入部署地址」，打开本轮连接描述。也可手工填入下方地址。'
        $phoneOrigin
    )
    if ($lan) {
        $ca = Join-Path $State 'TLS/ca.crt'
        if ($DownloadReady) {
            $instructions += @(
                '手机浏览器已信任本实例证书时，可下载这两份公开文件。'
                "$phoneOrigin/api/deployment/connection.json"
                "$phoneOrigin/api/deployment/ca.crt"
            )
        } else { $instructions += '本轮 HTTPS 文件下载未就绪，可直接传输这两份本地公开文件。' }
        $instructions += @(
            "直接用浏览器打开局域网 HTTPS 时，请核对指纹并将公开 CA 导入当前用户的受信任根证书颁发机构：$ca"
            "浏览器尚未信任本实例时，可直接传输上方连接描述和这份公开 CA：$ca"
            "核对 CA 的完整 SHA256 指纹：$CaFingerprint"
            '验证连接时请允许访问本地网络，保持部署终端开启。'
        )
        @($title) + $instructions | Add-Content -LiteralPath (Join-Path $State 'Logs/phone-setup.log') -Encoding utf8
    } else { $instructions += '选择「验证并连接」并核对实例身份。' }
    Write-JobsEnterChoiceText $title
    foreach ($line in $instructions) {
        if ($line.StartsWith('https://')) {
            Write-DeploymentUrls $line -Style '1'
        } else { Write-Host $line }
    }
}
# A failed or late tunnel never unconditionally ends a healthy local session; stale public QR/descriptor are retired.
function Recover-TunnelToLocal([string]$Reason) {
    $script:RecoveringTunnel=$true
    try{
        Stop-Tunnel
        $script:TunnelProcess=$null
        $lanOrigin="https://${BindAddress}:$HttpsPort"
        if ($script:PublicURL -cne $lanOrigin -or !$script:ActiveBackend -or $ActiveBackend.HasExited) {
            Expire-AccessQR
            Write-PrivateJson (Join-Path $State 'connection.json') @{status='unavailable'}
            Switch-BackendOrigin $lanOrigin 'lan'
            Publish-CurrentConnection
        }
        Write-Host ($Reason+'；局域网 HTTPS 继续可用，可在菜单重试、诊断和停止。')
    }finally{$script:RecoveringTunnel=$false}
}
# Check direct DNS/TCP to both Cloudflare regions before starting a tunnel.
function Test-CloudflareNetwork {
    $log=Join-Path $State 'Logs/quick-diagnostics.log'
    $reachable=$false
    foreach ($edge in @('region1.v2.argotunnel.com','region2.v2.argotunnel.com')) {
        $connection=[Net.Sockets.TcpClient]::new()
        try {
            if ($connection.ConnectAsync($edge,7844).Wait(4000) -and $connection.Connected) {
                $reachable=$true
                break
            }
            "$edge TCP 7844 connection timed out." | Add-Content -LiteralPath $log -Encoding utf8
        } catch {
            "$edge TCP 7844 connection failed." | Add-Content -LiteralPath $log -Encoding utf8
        } finally {
            $connection.Dispose()
        }
    }
    if (!$reachable) { return $false }
    $probe=Invoke-Capture $Curl @('--noproxy','*','--silent','--show-error','--max-time','8','--output','NUL','https://api.trycloudflare.com/') 9
    return ($probe.code -eq 0)
}
function Test-QuickToolCapability([string]$Path) {
    if (!$Path) { return $false }
    $help = Invoke-Capture $Path @('tunnel','--help') 8
    if ($help.code -ne 0) { return $false }
    foreach ($flag in @('--url','--config','--origin-ca-pool','--origin-server-name','--no-autoupdate')) {
        if (!$help.text.Contains($flag)) { return $false }
    }
    return $true
}
# 最新稳定版不可用时仅复用通过原生架构、版本和 HTTPS 回源能力检查的候选。
function Resolve-QuickTool {
    $installed = Get-Command 'cloudflared.exe' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    $candidate = if ($env:JOBS_IM_CLOUDFLARED_BIN) { $env:JOBS_IM_CLOUDFLARED_BIN }
                 elseif ($script:Cloudflared) { $script:Cloudflared }
                 elseif ($installed) { $installed.Source }
                 else { '' }
    try {
        return Resolve-LatestTool 'cloudflared' $candidate -SingleAttempt
    } catch {
        if (!(Test-ToolCandidate $candidate 'cloudflared') -or !(Test-QuickToolCapability $candidate)) { throw }
        $actual = Invoke-Capture $candidate @('--version') 8
        $message = 'cloudflared 官方稳定版更新未完成；复用通过回源能力检查的 '+$actual.text.Trim()+ '。'
        $message | Add-Content -LiteralPath (Join-Path $State 'Logs/quick-diagnostics.log') -Encoding utf8
        Write-Host $message
        return $candidate
    }
}
# Public access remains opt-in; failures preserve or recover the verified LAN origin.
function Select-QuickTimeoutAction([switch]$RetryOnly) {
    if ($Host.Name -cne 'ConsoleHost' -or [Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { return 'lan' }
    Clear-DeploymentProgress
    $items=@('retry|重新建立临时穿透','lan|回退到局域网')
    if (!$RetryOnly) { $items=@('wait|继续等待当前临时域名')+$items }
    return (Select-KeyboardChoice $items '临时公网 HTTPS 尚未就绪。↑/↓ 选择，回车确认。Esc 回退到局域网。' -KeyboardOnly)
}
function Try-EnableQuick {
    if ($Mode -ne 'local' -or $AccessMode -ne 'lan') { return $false }
    try { Wait-BackendReady $script:ActiveBackend }
    catch { Write-Host '局域网严格 HTTPS 健康未通过；未启动穿透。'; return $false }
    if ((Select-KeyboardChoice @('cancel|取消公开，继续局域网','public|明确公开临时 HTTPS（仅合成资料）') '取得链接者可访问 JobsIM 网页与 API 入口。关闭运行终端后地址失效。') -ne 'public') { return $false }
    $stage='公网工具及网络准备'
    try{
        $script:RecoveringTunnel=$true
        if($script:TunnelProcess){Stop-Tunnel;$script:TunnelProcess=$null}
        $script:Cloudflared = Resolve-QuickTool
        if (!(Test-QuickToolCapability $Cloudflared)) { throw '隧道工具缺少 HTTPS 回源验证所需参数。' }
        if (!(Test-CloudflareNetwork)) { throw 'Cloudflare 接口网络未通过。' }
        do {
            $stage='Cloudflare 临时域名分配'
            try { $attempt=Start-QuickTunnel }
            catch {
                Write-QuickDiagnostic '本轮 Cloudflare Tunnel 未能分配可用域名。'
                $choice=Select-QuickTimeoutAction -RetryOnly
                if ($choice -cne 'retry') { throw }
                Stop-Tunnel
                $script:TunnelProcess=$null
                continue
            }
            $address=$attempt.url
            $stage='切换并检查本机 HTTPS 源站'
            Switch-BackendOrigin $address 'quick'
            $stage='等待 cloudflared 注册连接'
            try { Wait-QuickTunnelRegistration $attempt }
            catch {
                Write-QuickDiagnostic '本轮 Cloudflare Tunnel 尚无可用连接。'
                $choice=Select-QuickTimeoutAction -RetryOnly
                if ($choice -cne 'retry') { throw }
                Stop-Tunnel
                $script:TunnelProcess=$null
                continue
            }
            $stage='验证临时域名的公网 HTTPS 与实例身份'
            do {
                $choice='ready'
                try { Wait-QuickPublicOrigin $address $script:ExpectedDeploymentId }
                catch [TimeoutException] { $choice=Select-QuickTimeoutAction }
            } while ($choice -ceq 'wait')
            if ($choice -ceq 'retry') {
                Stop-Tunnel
                $script:TunnelProcess=$null
            } elseif ($choice -cne 'ready') { throw '临时公网 HTTPS 尚未就绪，回退到局域网。' }
        } while ($choice -ceq 'retry')
        $stage='验证公网网页并发布地址'
        Publish-CurrentConnection -VerifiedQuickOrigin $address
        $publicMessage="本轮临时公网 HTTPS 健康通过：$address"
        if (!$script:DeferDeploymentResults -or $script:DeploymentResultPrinted) { Write-DeploymentUrls $publicMessage -Style '1;31' }
        $publicMessage | Add-Content -LiteralPath (Join-Path $State 'Logs/quick-diagnostics.log') -Encoding utf8
        return $true
    }catch{
        $message="临时公网入口未发布（$stage 未通过），诊断日志：$(Join-Path $State 'Logs/quick-diagnostics.log')"
        $message | Add-Content -LiteralPath (Join-Path $State 'Logs/quick-diagnostics.log') -Encoding utf8
        Recover-TunnelToLocal $message
        return $false
    }finally{$script:RecoveringTunnel=$false}
}
# Match existing physical clusters to their own major, defaulting new instances to PostgreSQL 19.
function Get-RequiredPostgresMajor {
    $major = ''
    foreach ($name in @('business','journal')) {
        $file = Join-Path $State "Postgres/$name/PG_VERSION"
        Assert-PlainPath $file
        if (!(Test-Path -LiteralPath $file)) { continue }
        if (!(Test-Path -LiteralPath $file -PathType Leaf)) { throw "PostgreSQL $name 的版本标记无效。" }
        $version = [IO.File]::ReadAllText($file).Trim()
        if ($version -notin @('18','19')) { throw "PostgreSQL $name 主版本不受支持，请先迁移现有集群。" }
        if ($major -and $major -ne $version) { throw '业务库和独立日志库的 PostgreSQL 主版本不同，请完成两库迁移后重试。' }
        $major = $version
    }
    if ($major) { return $major }
    return '19'
}
# Discover native PostgreSQL tools for the required major using installed bin directories.
function Select-PostgresTools([switch]$HostChat) {
    $pgMajor=Get-RequiredPostgresMajor
    $candidates=[Collections.Generic.List[string]]::new()
    if($env:JOBS_IM_PG_BIN){$candidates.Add([IO.Path]::GetFullPath($env:JOBS_IM_PG_BIN))}
    $command=Get-Command 'initdb.exe' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if($command){$candidates.Add([IO.Path]::GetDirectoryName($command.Source))}
    $installation=Join-Path $env:ProgramFiles 'PostgreSQL'
    if(Test-Path -LiteralPath $installation){foreach($directory in @(Get-ChildItem -LiteralPath $installation -Directory)){$candidates.Add((Join-Path $directory.FullName 'bin'))}}
    $healthy=@()
    foreach($candidate in @($candidates.ToArray()|Select-Object -Unique)){
        try{
            Assert-PlainPath $candidate
            $complete=$true;foreach($leaf in @('initdb.exe','postgres.exe','pg_ctl.exe','psql.exe','pg_dump.exe','pg_restore.exe')){if(!(Test-Path -LiteralPath (Join-Path $candidate $leaf) -PathType Leaf)){$complete=$false}}
            if(!$complete){continue}
            $reply=Invoke-Capture (Join-Path $candidate 'pg_dump.exe') @('--version') 8
            if($reply.code -eq 0 -and $reply.text -match "^pg_dump \(PostgreSQL\) $pgMajor\.\d+(?:\s|$)"){
                if (!$HostChat -or (Test-ToolCandidate (Join-Path $candidate 'pg_dump.exe') 'postgres')) {
                    $healthy+=$candidate
                }
            }
        }catch{}
    }
    if ($HostChat) {
        if (!$healthy.Count) { throw "宿主调试需要已有原生 PostgreSQL $pgMajor.x；请设置 JOBS_IM_PG_BIN。" }
        $script:PgBin = $healthy[0]
    } else {
        $items = @()
        for ($index=0; $index -lt $healthy.Count; $index++) {
            $items += ('candidate'+$index+"|已发现健康 PostgreSQL $pgMajor.x 工具："+$healthy[$index])
        }
        $items += @("manual|选择或拖入本机已安装的 PostgreSQL $pgMajor.x bin 目录",'cancel|取消（不下载无摘要EDB包）')
        while ($true) {
            $choice = Select-KeyboardChoice $items "选择已有原生 PostgreSQL $pgMajor.x 工具，自动创建本实例双集群；共享安装保留" -AllowBack
            if ($choice -eq 'back') { return 'back' }
            if ($choice -eq 'cancel') { throw '已取消 PostgreSQL 准备，未创建数据库。' }
            if ($choice -eq 'manual') {
                $reply = Read-JobsConfigChoice "拖入或输入已有的 PostgreSQL $pgMajor.x bin 目录；空行取消：" -AllowBack
                if ($reply.Back) { continue }
                $path = $reply.Answer
                if ([string]::IsNullOrWhiteSpace($path)) { throw '已取消 PostgreSQL 准备。' }
                if ($path.Length -ge 2 -and $path.StartsWith('"') -and $path.EndsWith('"')) {
                    $path = $path.Substring(1,$path.Length-2)
                }
                $script:PgBin = [IO.Path]::GetFullPath($path)
            } else { $script:PgBin = $healthy[[int]$choice.Substring(9)] }
            break
        }
    }
    Assert-PlainPath $PgBin
    foreach($leaf in @('initdb.exe','postgres.exe','pg_ctl.exe','psql.exe','pg_dump.exe','pg_restore.exe')){if(!(Test-Path -LiteralPath (Join-Path $PgBin $leaf) -PathType Leaf)){throw '所选bin工具不完整，不能继续。'}}
    if(!(Test-ToolCandidate (Join-Path $PgBin 'pg_dump.exe') 'postgres')){throw 'PostgreSQL 工具架构/版本不匹配，不能用仿真包代替原生。'}
    $version=Invoke-Capture (Join-Path $PgBin 'pg_dump.exe') @('--version') 8
    if($version.code -ne 0 -or $version.text -notmatch "^pg_dump \(PostgreSQL\) $pgMajor\.\d+(?:\s|$)"){throw "此实例需要 PostgreSQL $pgMajor.x，主版本升级需单独迁移。"}
}
# Choose automatic instance-owned clusters by default; existing external database configuration is an explicit advanced route.
function Select-DatabaseRoute([switch]$HostChat) {
    $profile=Join-Path $State 'Postgres/journal.connection-profile.json'
    if(Test-Path -LiteralPath $profile){
        Assert-PlainPath $profile;$script:PgProfile=Get-Content -LiteralPath $profile -Raw|ConvertFrom-Json
        if($PgProfile.project -cne $Repo -or $PgProfile.state -cne $State -or $PgProfile.schema -ne 1){throw 'PostgreSQL 原点配置不属于本实例。'}
        if(!$PgProfile.initialized){throw '上次 PostgreSQL 初始化未完成，保留原件并停止。'}
        $script:DatabaseRoute='managed';$script:PgBin=$PgProfile.bin;$script:DatabaseURLs=@{};foreach($property in $PgProfile.urls.PSObject.Properties){$DatabaseURLs[$property.Name]=[string]$property.Value};return
    }
    $choice = if ($HostChat) { 'managed' } else {
        Select-KeyboardChoice @('managed|本实例的两个原生 PostgreSQL 集群自动准备（默认，无需填写数据库URL）','external|高级：复用维护者已注入的8 域外部 PostgreSQL（永久保留）','cancel|取消') '数据源路线；首次不会接管既有外部数据库'
    }
    if($choice -eq 'cancel'){throw '已取消数据库准备。'}
    if($choice -eq 'managed' -and (Test-Path -LiteralPath (Join-Path $State 'Application/instance.json'))){throw '已有实例未登记托管 PostgreSQL，不能自动切换数据源；请选择原外部库或新state，迁移须走恢复合同。'}
    $script:DatabaseRoute=$choice
    if($choice -eq 'external'){foreach($role in $Roles){$null=Database-Environment $role}}
}
# Validate a private managed profile before using stored URLs or issuing pg_ctl to its own data directories.
function Read-ManagedPgProfile {
    $file=Join-Path $State 'Postgres/journal.connection-profile.json'
    if(!(Test-Path -LiteralPath $file)){return $null}
    Assert-PlainPath $file
    $profile=Get-Content -LiteralPath $file -Raw|ConvertFrom-Json
    if($profile.schema -ne 1 -or $profile.project -cne $Repo -or $profile.state -cne $State -or $profile.route -cne 'managed'){throw '托管 PostgreSQL 配置归属不明，停止。'}
    Assert-PlainPath $profile.bin
    foreach($role in $Roles){
        $uri=[Uri][string]$profile.urls.$role
        $expectedPort=if($role -eq 'journal'){$profile.journalPort}else{$profile.businessPort}
        if($uri.Scheme -notin @('postgres','postgresql') -or $uri.Host -cne '127.0.0.1' -or $uri.Port -ne $expectedPort -or $uri.AbsolutePath -cne ('/jobsim_'+$role)){throw '托管 PostgreSQL 路由偏离本实例原配置，未使用。'}
    }
    return $profile
}
# Create clusters and per-domain non-superuser credentials only in a fresh, origin-owned state.
function Initialize-ManagedPg {
    if($script:DatabaseRoute -ne 'managed'){return}
    $profile=Read-ManagedPgProfile
    if($profile){$script:PgProfile=$profile;Start-ManagedPg;return}
    $root=Join-Path $State 'Postgres';Protect-Directory $root
    if(@(Get-ChildItem -LiteralPath $root -Force).Count){throw '未登记 PostgreSQL 目录非空，保留且不初始化/接管。'}
    $businessPort=if($Action -eq 'host-run'){$HostChatPortLayout.business}elseif($env:JOBS_IM_BUSINESS_PG_PORT){[int]$env:JOBS_IM_BUSINESS_PG_PORT}else{17432}
    $journalPort=if($Action -eq 'host-run'){$HostChatPortLayout.journal}elseif($env:JOBS_IM_JOURNAL_PG_PORT){[int]$env:JOBS_IM_JOURNAL_PG_PORT}else{17433}
    foreach($port in @($businessPort,$journalPort)){
        if($port -lt 1025 -or $port -gt 65535 -or $port -eq $HttpsPort -or $port -eq $NatsPort -or $port -in @($RolePort..$RoleLast) -or (Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue)){throw '专属 PostgreSQL 端口无效/占用，不接管现有服务。'}
    }
    if($businessPort -eq $journalPort){throw '业务 PostgreSQL 与 journal PostgreSQL 必须使用独立集群和端口。'}
    $urls=@{};foreach($role in $Roles){$password=[Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(32)).ToLowerInvariant();$port=if($role -eq 'journal'){$journalPort}else{$businessPort};$urls[$role]="postgresql://jobsim_$role`:$password@127.0.0.1:$port/jobsim_$role`?sslmode=disable"}
    $profile=[pscustomobject]@{schema=1;route='managed';project=$Repo;state=$State;bin=$PgBin;businessPort=$businessPort;journalPort=$journalPort;urls=$urls;initialized=$false}
    foreach($name in @('business','journal')){
        $passwordFile=Join-Path $root ($name+'.admin.password')
        [IO.File]::WriteAllText($passwordFile,[Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(32)).ToLowerInvariant());Protect-SecretFile $passwordFile
        Invoke-Tool (Join-Path $PgBin 'initdb.exe') @('-D',(Join-Path $root $name),'--username=jobsim_admin','--auth-host=scram-sha-256','--auth-local=scram-sha-256',('--pwfile='+$passwordFile),'--encoding=UTF8','--no-instructions')
    }
    Write-PrivateJson (Join-Path $root 'journal.connection-profile.json') $profile
    $script:PgProfile=$profile;$script:DatabaseURLs=$urls
    $script:CreatingPg=$true
    Start-ManagedPg
    foreach($role in $Roles){
        $name=if($role -eq 'journal'){'journal'}else{'business'};$port=if($role -eq 'journal'){$journalPort}else{$businessPort}
        $admin=[IO.File]::ReadAllText((Join-Path $root ($name+'.admin.password')))
        $uri=[Uri]$urls[$role];$password=[Uri]::UnescapeDataString($uri.UserInfo.Split(':',2)[1]);$username='jobsim_'+$role
        $pgEnvironment=@{PGHOST='127.0.0.1';PGPORT=[string]$port;PGUSER='jobsim_admin';PGPASSWORD=$admin;PGDATABASE='postgres'}
        Invoke-PgSQL ("CREATE ROLE $username LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE PASSWORD '$password';") $pgEnvironment
        Invoke-PgSQL ("CREATE DATABASE $username OWNER $username;") $pgEnvironment
        $pgEnvironment.PGDATABASE=$username
        Invoke-PgSQL ("GRANT EXECUTE ON FUNCTION pg_control_system() TO $username;") $pgEnvironment
        $password='';$admin='';$pgEnvironment.Clear()
    }
    $script:CreatingPg=$false
    $profile.initialized=$true;Write-PrivateJson (Join-Path $root 'journal.connection-profile.json') $profile
}
# Start only this instance's recorded data roots and keep separate physical cluster processes in the owned Job.
function Start-ManagedPg {
    $profile=Read-ManagedPgProfile;if(!$profile){return}
    if(!$profile.initialized -and !$script:CreatingPg){throw '本实例 PostgreSQL 初始化未完成，保留现场，不猜测补建角色。'}
    $script:PgProfile=$profile;$script:DatabaseURLs=@{};foreach($property in $profile.urls.PSObject.Properties){$DatabaseURLs[$property.Name]=[string]$property.Value}
    foreach($name in @('business','journal')){
        $port=if($name -eq 'journal'){$profile.journalPort}else{$profile.businessPort};$data=Join-Path $State ('Postgres/'+$name)
        $receiptFile=Join-Path $State ('pg-'+$name+'-process.json')
        if(Test-Path -LiteralPath $receiptFile){
            $receipt=Get-Content -LiteralPath $receiptFile -Raw|ConvertFrom-Json;$existing=Get-Process -Id $receipt.pid -ErrorAction SilentlyContinue
            if($existing){if($existing.StartTime.ToUniversalTime().Ticks.ToString() -cne $receipt.started -or $existing.Path -cne $receipt.path -or $receipt.data -cne $data -or (Get-FileHash -LiteralPath $existing.Path -Algorithm SHA256).Hash -cne $receipt.sha256){throw 'PG PID/原工具/数据路径变化，未接管。'};continue}
        }
        if(Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue){throw '托管 PostgreSQL 端口被其他资源占用，不接管。'}
        Assert-PlainPath $data
        $binary=Join-Path $profile.bin 'postgres.exe';$ctl=Join-Path $profile.bin 'pg_ctl.exe'
        $process=(Start-ConsoleProcess $binary ([string[]]@('-D',$data,'-h','127.0.0.1','-p',[string]$port,'-c','shared_buffers=64MB','-c','max_connections=64')) $State @{})
        Write-PrivateJson $receiptFile @{pid=$process.Id;started=$process.StartTime.ToUniversalTime().Ticks.ToString();path=$binary;sha256=(Get-FileHash -LiteralPath $binary -Algorithm SHA256).Hash;data=$data;ctl=$ctl;ctlSHA=(Get-FileHash -LiteralPath $ctl -Algorithm SHA256).Hash;groupCreated=$true}
        $admin=[IO.File]::ReadAllText((Join-Path $State ('Postgres/'+$name+'.admin.password')))
        $ready=$false
        for($attempt=0;$attempt -lt 40;$attempt++){
            if($process.HasExited){break}
            try{Invoke-Tool (Join-Path $profile.bin 'psql.exe') @('--no-psqlrc','--set','ON_ERROR_STOP=1','--command','SELECT 1') @{PGHOST='127.0.0.1';PGPORT=[string]$port;PGUSER='jobsim_admin';PGPASSWORD=$admin;PGDATABASE='postgres'};$ready=$true;break}catch{Start-Sleep -Milliseconds 250}
        }
        $admin='';if(!$ready){throw '本次托管 PostgreSQL 未就绪，不启动后端。'}
    }
}
# Exact receipts and postmaster.pid must agree before pg_ctl sends a fast, checkpointed shutdown to owned clusters.
function Stop-ManagedPg {
    foreach($name in @('business','journal')){
        $file=Join-Path $State ('pg-'+$name+'-process.json')
        if(!(Test-Path -LiteralPath $file)){continue};Assert-PlainPath $file
        $receipt=Get-Content -LiteralPath $file -Raw|ConvertFrom-Json;$process=Get-Process -Id $receipt.pid -ErrorAction SilentlyContinue
        if(!$process){continue}
        try{
            $expected=Join-Path $State ('Postgres/'+$name)
            if($receipt.data -cne $expected -or $process.StartTime.ToUniversalTime().Ticks.ToString() -cne $receipt.started -or $process.Path -cne $receipt.path -or (Get-FileHash -LiteralPath $process.Path -Algorithm SHA256).Hash -cne $receipt.sha256 -or (Get-FileHash -LiteralPath $receipt.ctl -Algorithm SHA256).Hash -cne $receipt.ctlSHA){throw '托管 PostgreSQL 身份/工具摘要不匹配，未发送停止请求。'}
            Assert-PlainPath $expected
            $postmaster=Join-Path $expected 'postmaster.pid'
            if(!(Test-Path -LiteralPath $postmaster) -or (Get-Content -LiteralPath $postmaster -TotalCount 1) -cne [string]$receipt.pid){throw 'postmaster PID与本实例收据不匹配。'}
            Invoke-Tool $receipt.ctl @('-D',$expected,'stop','-m','fast','-w','-t','15')
            if(!$process.WaitForExit(15000)){throw '托管 PostgreSQL 没有完成停止/检查点，保留数据。'}
        }finally{$process.Dispose()}
    }
}
# Retain the independent journal, matching instance secret, trust/credential material and ownership proof in every ordinary mode.
function Get-RetainedRecoveryRows($Rows, [string]$Choice = 'clear') {
    if ($Choice -eq 'preserve') {
        return @($Rows | Where-Object { $_.path -ceq 'owner.json' -or $_.path -match '^(Application|Postgres|JournalDatabase|Secrets|TLS)(/|$)' })
    }
    $retained=@($Rows|Where-Object{
        $_.path -ceq 'owner.json' -or $_.path -ceq 'Application/instance.json' -or
        $_.path -match '^(JournalDatabase|Secrets|TLS)(/|$)' -or
        $_.path -match '^Postgres/journal(?:/|\.|$)'
    })
    $parents=@()
    if(@($retained|Where-Object{$_.path -ceq 'Application/instance.json'}).Count){$parents+='Application'}
    if(@($retained|Where-Object{$_.path -match '^Postgres/journal(?:/|\.|$)'}).Count){$parents+='Postgres'}
    return @($Rows|Where-Object{$_.path -in $parents -or $_.path -in @($retained|ForEach-Object{$_.path})})
}
# A decryptable CMS is not a complete backup unless its exact required dump/manifest set is present once with safe paths.
function Assert-BackupManifest([string]$Manifest,[string[]]$Required) {
    $entries=@(Get-Content -LiteralPath $Manifest|Where-Object{$_ -ne ''}|ForEach-Object{([string]$_).Replace('\','/') -replace '^(\./)+',''})
    foreach($entry in $entries){if($entry -match '(^/|:|(^|/)\.\.(/|$)|[\r\n\t])'){throw '解密归档含越界/非法路径，未授予清理资格。'}}
    $files=@($entries|Where-Object{!$_.EndsWith('/')})
    if(@($files|Select-Object -Unique).Count -ne $files.Count){throw '解密归档含重复文件，未授予清理资格。'}
    foreach($name in $Required){if(@($files|Where-Object{$_ -ceq $name}).Count -ne 1){throw '解密备份缺少必需broker清单/域dump/配置/实例身份，保留源。'}}
}
# SQL containing new random role passwords is streamed to stdin, never argv, logs or a source file.
function Invoke-PgSQL([string]$SQL,[hashtable]$Environment) {
    $start=[Diagnostics.ProcessStartInfo]::new();$start.FileName=Join-Path $PgBin 'psql.exe';$start.UseShellExecute=$false;$start.RedirectStandardInput=$true;$start.RedirectStandardOutput=$true;$start.RedirectStandardError=$true
    foreach($argument in @('--no-psqlrc','--set','ON_ERROR_STOP=1')){$start.ArgumentList.Add($argument)}
    foreach($name in $Environment.Keys){$start.Environment[$name]=[string]$Environment[$name]}
    $process=[Diagnostics.Process]::Start($start)
    try{
        [JobsIMOwnedConsole]::Track($process)
        $out=$process.StandardOutput.ReadToEndAsync();$err=$process.StandardError.ReadToEndAsync()
        $process.StandardInput.WriteLine($SQL);$process.StandardInput.Close();$SQL=''
        if(!(Wait-DeploymentProcess $process 30000)){$process.Kill($true);$process.WaitForExit();throw '本次数据库初始化超时，保留现场。'}
        if($process.ExitCode -ne 0){throw '本次数据库初始化失败，未回显可能含秘密的SQL错误。'}
    }finally{$process.Dispose()}
}

# The public descriptor follows the actual TLS endpoint; the private origin CA never becomes a Cloudflare edge trust root.
function New-ConnectionDescriptor($Bootstrap,[string]$Fingerprint) {
    $connection=@{deploymentId=$Bootstrap.deploymentId;name='JobsIM';url=$script:PublicURL;protocolVersion=$Bootstrap.protocolVersion}
    if($Mode -eq 'local' -and $AccessMode -eq 'quick'){$connection.tlsTrust='system';$connection.originURL="https://${BindAddress}:$HttpsPort";$connection.originCaSha256=$Fingerprint}
    else{$connection.tlsTrust='instance-ca';$connection.caSha256=$Fingerprint}
    return $connection
}
# A paired stop request fences late retry/fallback starts in the exact old host without signaling an unrelated process.
function Request-HostStop {
    $file=Join-Path $State 'host-process.json';if(!(Test-Path -LiteralPath $file)){return}
    Assert-PlainPath $file;$hostRecord=Get-Content -LiteralPath $file -Raw|ConvertFrom-Json
    if([int]$hostRecord.pid -eq $PID -or ($hostRecord.PSObject.Properties['active'] -and !$hostRecord.active)){return}
    $process=Get-Process -Id $hostRecord.pid -ErrorAction SilentlyContinue
    if(!$process){return}
    try{
        if($process.StartTime.ToUniversalTime().Ticks.ToString() -cne $hostRecord.started){throw '原宿主PID已复用，未提交停止请求。'}
        Write-PrivateJson (Join-Path $State 'stop-request.json') @{pid=$hostRecord.pid;started=$hostRecord.started;runId=$(if($hostRecord.PSObject.Properties['runId']){$hostRecord.runId}else{''});nonce=[Guid]::NewGuid().ToString('N')}
    }finally{$process.Dispose()}
}
# A stop already requested for this host prevents a late Quick callback from reviving its backend.
function Test-HostStopRequest {
    $file=Join-Path $State 'stop-request.json';if(!(Test-Path -LiteralPath $file)){return}
    Assert-PlainPath $file;$request=Get-Content -LiteralPath $file -Raw|ConvertFrom-Json
    if (!$request.PSObject.Properties['runId'] -or $request.runId -cne $script:RunId -or [int]$request.pid -ne $PID) { return $false }
    $process = Get-Process -Id $PID
    try { return $request.started -ceq $process.StartTime.ToUniversalTime().Ticks.ToString() }
    finally { $process.Dispose() }
}
function Assert-NoHostStop {
    if (Test-HostStopRequest) { throw '本宿主已收到配对停止请求，不再重启本轮应用。' }
}
# Query the actual destination volume; this is a reserve policy, not a claimed Windows minimum configuration.
function Get-FreeDiskBytes([string]$Path) {
    $root=[IO.Path]::GetPathRoot([IO.Path]::GetFullPath($Path))
    return [long]([IO.DriveInfo]::new($root).AvailableFreeSpace)
}
# Keep the 4 GiB reserve untouched, rejecting negative/overflowing additional budgets.
function Assert-DiskBudget([string]$Path,[long]$Additional=0,[switch]$Report) {
    $free=Get-FreeDiskBytes $Path
    $reserve=4L*1024*1024*1024
    $invalid=$Additional -lt 0 -or $free -lt $reserve -or $Additional -gt $free-$reserve
    if ($Report -or $invalid) {
        $gb=1000000000
        $display=[string]::Format(
            [Globalization.CultureInfo]::InvariantCulture,
            '磁盘门禁｜实际可用 {0:F2} GB｜保留 {1:F2} GB｜本步预算 {2:F2} GB',
            ([decimal]$free/$gb),([decimal]$reserve/$gb),([decimal]$Additional/$gb)
        )
        Write-Host $display
    }
    if ($invalid) { throw '目标卷空间不足或本步磁盘预算无效，保留数据并停止。' }
}
# Stream only verified-origin HTTPS downloads, reserving the announced size and checking every actual write.
function Receive-ToolArchive([string]$URL,[string]$Destination) {
    $client=[Net.Http.HttpClient]::new();$client.Timeout=[TimeSpan]::FromSeconds(90)
    $response=$null;$input=$null;$output=$null
    $row=New-DownloadProgress
    try{
        Write-DeploymentUrls "依赖下载｜$URL → $Destination"
        $timer=[Diagnostics.Stopwatch]::StartNew()
        $headers=$client.GetAsync($URL,[Net.Http.HttpCompletionOption]::ResponseHeadersRead)
        while (!$headers.IsCompleted) {
            Start-Sleep -Milliseconds 200
            Write-DownloadProgress $row "依赖下载｜正在等待服务器响应，已用 $([math]::Floor($timer.Elapsed.TotalSeconds))s"
        }
        $response=$headers.GetAwaiter().GetResult()
        [void]$response.EnsureSuccessStatusCode()
        if($response.RequestMessage.RequestUri.Scheme -cne 'https'){throw '工具下载离开HTTPS，拒绝写入。'}
        $length=$response.Content.Headers.ContentLength
        if($null -ne $length -and $length -gt 0){Assert-DiskBudget $Destination ([long]$length)}else{Assert-DiskBudget $Destination 0}
        $input=$response.Content.ReadAsStreamAsync().GetAwaiter().GetResult()
        $output=[IO.File]::Open($Destination,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        $buffer=[byte[]]::new(65536);$written=0L
        while($true){
            if($timer.Elapsed.TotalSeconds -gt 180){throw [TimeoutException]::new('本次工具下载总时限已到，保留原环境。')}
            $timeout=[Threading.CancellationTokenSource]::new([TimeSpan]::FromSeconds(30))
            try {
                $read=$input.ReadAsync($buffer,0,$buffer.Length,$timeout.Token)
                while (!$read.IsCompleted) {
                    Start-Sleep -Milliseconds 200
                    Write-DownloadProgress $row "依赖下载｜已用 $([math]::Floor($timer.Elapsed.TotalSeconds))s，已写入 $written 字节"
                }
                $count=$read.GetAwaiter().GetResult()
            } catch [OperationCanceledException] {
                throw [TimeoutException]::new('本次工具下载流超时，保留原环境。')
            } finally { $timeout.Dispose() }
            if($count -le 0){break}
            Assert-DiskBudget $Destination $count
            $output.Write($buffer,0,$count);$written+=$count
            Write-DownloadProgress $row "依赖下载｜已用 $([math]::Floor($timer.Elapsed.TotalSeconds))s，已写入 $written 字节"
        }
        $output.Flush($true)
        if($null -ne $length -and $length -ge 0 -and $written -ne $length){throw '下载实际字节数与Content-Length不符，未执行工具。'}
        Clear-DownloadProgress $row
        Write-Host "依赖下载｜已接收 $written 字节，正在核对完整性。"
    }finally{Clear-DownloadProgress $row;if($output){$output.Dispose()};if($input){$input.Dispose()};if($response){$response.Dispose()};$client.Dispose()}
}
# Derive backup headroom from actual source and dump sizes, with room for tar/CMS/decrypt copies and metadata.
function Assert-BackupBudget([string]$Stage,[string[]]$Files) {
    $bytes=0L;$entries=0L
    foreach($row in @(Get-ResourceSnapshot)){
        $entries++
        if($row.type -eq 'file'){$size=(Get-Item -LiteralPath (Join-Path $State $row.path)).Length;if($size -gt [long]::MaxValue-$bytes){throw '备份源大小溢出。'};$bytes+=$size}
    }
    foreach($name in $Files){$size=(Get-Item -LiteralPath (Join-Path $Stage $name)).Length;if($size -gt [long]::MaxValue-$bytes){throw '备份大小溢出。'};$bytes+=$size;$entries++}
    if($entries -gt (([long]::MaxValue-$bytes)/2048)){throw '备份预算溢出。'}
    $total=$bytes+2048L*$entries
    if($total -gt (([long]::MaxValue-67108864)/6)){throw '备份预算溢出。'}
    $additional=6L*$total+64L*1024*1024
    Assert-DiskBudget $Backups $additional
    Write-Host ("备份预算：按当前源/dump实际$bytes 字节及$entries 个条目计算，新增预留$additional 字节，另保留4GiB。")
}

# Query actual logical database size with private libpq environment, never a password-bearing argument.
function Get-DatabaseBudgetBytes([string]$Role,[string]$OutputFile) {
    $psql=Tool 'psql.exe' $(if($script:PgBin){Join-Path $script:PgBin 'psql.exe'}elseif($env:JOBS_IM_PG_BIN){Join-Path $env:JOBS_IM_PG_BIN 'psql.exe'}else{''})
    Invoke-Tool $psql @('--no-psqlrc','--tuples-only','--no-align','--set','ON_ERROR_STOP=1','--command','SELECT pg_database_size(current_database())') (Pg-Environment (Database-Environment $Role)) $OutputFile
    $value=0L
    if(![long]::TryParse([IO.File]::ReadAllText($OutputFile).Trim(),[ref]$value) -or $value -lt 0){throw '数据库实际大小无法可靠解析，未继续dump。'}
    return $value
}
# One native launch boundary keeps PID/Job creation injectable in explicitly isolated host tests.
function Start-ConsoleProcess([string]$Executable,[string[]]$Arguments,[string]$Directory,[hashtable]$Environment){
    if ($Action -eq 'host-run') { Assert-NoHostStop }
    return [JobsIMOwnedConsole]::Start($Executable,$Arguments,$Directory,$Environment)
}
. (Join-Path $Repo '部署/公共组件/数据库数据归零/reset.ps1')

# Only main orchestrates actions; check/plan/help do not create locks, secrets, caches or services.
function Main {
    Show-Introduction
    if($Check){$script:Action='check'};if($Plan){$script:Action='plan'}
    if($Check -and $Plan){throw '-Check/-Plan不可同时使用。'}
    if ($Mode -and $Action -notin @('check','plan')) {
        throw '-Mode 仅用于 check 或 plan。部署时请用菜单选择模式，查询或维护已有实例请用 -State 指定实例目录。'
    }
    $hostChat = $Action -eq 'host-run'
    if ($hostChat -and (!$Yes -or !$HostChatPathSupplied -or
        [IO.Path]::TrimEndingDirectorySeparator($State) -ieq $DefaultLocalState -or $Mode)) {
        throw '宿主调试须显式提供 -Yes 与独立绝对 -State，不接受默认实例或 -Mode。'
    }
    Assert-StatePath
    if($Action -eq 'help'){Write-Host '部署/反部署.ps1 check|plan|status|run|host-run|stop|backup|reset-database|undeploy [-State 目录] [-Mode local|server（仅计划）] [-Yes] [-NoBackup（仅stop）]';return}
    if ($Action -in @('check','plan')) { Show-ReadOnlyPlan; return }
    if ($IsWindows) {
        Initialize-HostChatState -ForRun:$hostChat
        Assert-StatePath
    }
    if ($Action -eq 'status') { Show-ReadOnlyPlan; return }
    if(!$IsWindows){throw '真实部署/反部署只支持Windows；当前宿主仅解析/隔离检查。'}
    if($Action -eq 'reset-database'){Reset-BusinessDatabases;return}
    Confirm-Action
    if($Action -in @('run','host-run')){
        Assert-DeploymentSources
        Initialize-OwnedConsole
        if ($hostChat) {
            if ([JobsIMOwnedConsole]::GetConsoleCP() -eq 0) { throw '宿主调试需与启动方共享 Windows 控制台。' }
            $script:Mode='local'
            $script:AccessMode='loopback'
            $script:QuickRequested=$false
            $script:BindAddress='127.0.0.1'
            $script:PublicURL="https://127.0.0.1:$HttpsPort"
            $script:HealthResolve=@()
        } else {
            Select-RunMode
            Initialize-HostChatState
        }
        Assert-StatePath;Assert-Owner
        $pendingReset = Join-Path $State 'Application/database-reset.pending'
        Assert-PlainPath $pendingReset
        if (Test-Path -LiteralPath $pendingReset) { throw '数据库归零尚未全部完成，请重新运行「数据库数据归零」。' }
        if (!$hostChat) {
            $profilePath = Join-Path $State 'Postgres/journal.connection-profile.json'
            Assert-PlainPath $profilePath
            $profileHash = if (Test-Path -LiteralPath $profilePath) { (Get-FileHash -LiteralPath $profilePath -Algorithm SHA256).Hash } else { '' }
            while ($true) {
                Select-DatabaseRoute
                if ($DatabaseRoute -eq 'managed' -and !$PgBin -and (Select-PostgresTools) -contains 'back') { continue }
                break
            }
        }
        Request-HostStop
        if ($hostChat) { Wait-RunFinalization 600 }
        Stop-Backend;Require-Stopped;Stop-Nats;Wait-RunFinalization;Stop-ManagedPg
        if (!$script:Lock) { Enter-Transaction }
        Assert-PlainPath $pendingReset
        if (Test-Path -LiteralPath $pendingReset) { throw '数据库归零尚未全部完成，请重新运行「数据库数据归零」。' }
        if (!$hostChat) {
            Assert-PlainPath $profilePath
            $currentProfileHash = if (Test-Path -LiteralPath $profilePath) { (Get-FileHash -LiteralPath $profilePath -Algorithm SHA256).Hash } else { '' }
            if ($currentProfileHash -cne $profileHash) { throw 'PostgreSQL 配置在确认后变化，已保留资料。请重新运行部署。' }
        }
        Prepare-State
        $preparationResult = '部署已取消'
        try {
            if ($hostChat) {
                Save-HostChatOwnership
                Write-CurrentHostProcess
            }
            $lifetimeNotice = '关闭此运行终端，服务将结束'
            Write-JobsEnterChoiceText $lifetimeNotice
            $lifetimeNotice | Add-Content -LiteralPath (Join-Path $State 'Logs/frontend-build.log') -Encoding utf8
            Start-DeploymentProgress
            if ($hostChat) { Find-HostChatTools } else { Find-Tools }
            if (!$hostChat) { Update-BackendModuleLocks }
            Set-DeploymentPhase '准备数据库'
            Initialize-ManagedPg
            Run-Instance
        } catch [Management.Automation.PipelineStoppedException] {
            throw
        } catch {
            $preparationResult = '部署失败'
            throw
        } finally {
            if ($DeploymentProgress) { Complete-DeploymentProgress $preparationResult }
            if(!$script:Lock){Enter-Transaction}
            $script:HostChatCleaningUp = $true
            try { Remove-HostChatReady }
            catch { Write-Host '宿主调试就绪收据未能按本轮身份清理，保留以供核对。' }
            Stop-Backend;Require-Stopped;Stop-Nats
            if($script:TunnelProcess -and !$TunnelProcess.HasExited){Stop-Tunnel}
            Expire-AccessQR
            Stop-ManagedPg
            try { Remove-SessionCertificate }
            catch { Write-Host '会话证书暂存未能按原路径清理，保留以供核对。' }
            try { Remove-LanHandoff }
            catch { Write-Host '本轮局域网下载暂存未能按原路径清理，保留以供核对。' }
            Seal-Origin
        }
        return
    }
    Assert-Owner
    if(!(Test-Path -LiteralPath $State)){Write-Host '实例目录不存在，无本地资源可反部署；外部 PostgreSQL 和共享工具未处理。';return}
    if($Action -eq 'undeploy'){
        if($NoBackup){throw '-NoBackup不能扩大为反部署清零；请在数据策略菜单中选择。'}
        $page = 'operation'
        $checkpointExists = Test-Path -LiteralPath (Join-Path $State 'undo.json')
        while ($true) {
            switch ($page) {
                operation {
                    $entry = Select-KeyboardChoice @('stop|仅停止并保留（默认）','clean|进入反部署清理','cancel|取消') '停止保留与反部署清理是不同操作' -AllowBack:(!$Yes)
                    if ($entry -eq 'back') { Confirm-Action; continue }
                    if ($entry -eq 'cancel') { return }
                    if ($entry -eq 'stop') { $script:Action='stop'; $script:NoBackup=$true; $page='done'; continue }
                    $page='scope'
                }
                { $_ -in @('scope','approval') } {
                    $approval = Confirm-Undeploy -AllowBack -ResumeConfirmation:($page -eq 'approval')
                    if ($approval -eq 'back') { $page='operation'; continue }
                    if (!$approval) { return }
                    $null = Read-Origin
                    if ($checkpointExists) { $page='done' } else { $page='reset' }
                }
                reset {
                    if ((Invoke-OptionalDatabaseReset undeploy -AllowBack) -contains 'back') { $page='approval' }
                    else { $page='done' }
                }
                done { break }
            }
            if ($page -eq 'done') { break }
        }
    }
    if($Action -eq 'backup' -or ($Action -eq 'undeploy' -and $DataChoice -eq 'backup') -or ($Action -eq 'stop' -and !$NoBackup)){Find-OperationalTools}
    Request-HostStop
    if ($HostChatPortLayout) { Wait-RunFinalization 600 }
    Stop-Backend;Require-Stopped;Stop-Nats;Wait-RunFinalization;Stop-ManagedPg
    if (!$script:Lock) { Enter-Transaction }
    if($Action -eq 'undeploy'){Undeploy-Instance;return}
    if($Action -eq 'backup' -or !$NoBackup){
        if(Test-Path -LiteralPath (Join-Path $State 'origin.json')){$existingOrigin=Read-Origin;if($existingOrigin.sealed -and !$existingOrigin.undoStarted){$script:Origin=$existingOrigin}}
        Backup-Instance
        if($script:Origin){Seal-Origin}
    }
    Write-Host '本实例已停止；PostgreSQL、应用数据、证书、备份与匹配钥全部保留。'
}
if($MyInvocation.InvocationName -ne '.'){
    try{Main;if($script:ExitStatus){exit $script:ExitStatus}}catch{Write-Error (Format-JobsExitCode $_.Exception.Message -ToError) -ErrorAction Continue;exit 2}
    finally{if($Lock){$Lock.Dispose();$script:Lock=$null}}
}
