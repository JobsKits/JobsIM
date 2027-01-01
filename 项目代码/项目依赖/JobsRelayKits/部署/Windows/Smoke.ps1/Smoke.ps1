#requires -Version 7.0
# Windows 独立测试，只用本机回环和临时目录。
$ErrorActionPreference = 'Stop'
if (!$IsWindows) { throw '需要 Windows 测试机' }
$Tmp = Join-Path ([IO.Path]::GetTempPath()) "JobsRelayKits 测试 $([Guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path $Tmp
$env:JR_HOME = Join-Path $Tmp 'Instance'
$env:JR_PORT = $env:JR_TEST_PORT ?? '17386'
$env:JR_API_PORT = $env:JR_TEST_API_PORT ?? '17086'
$env:JR_TLS_PORT = $env:JR_TEST_TLS_PORT ?? '17586'
Remove-Item Env:JR_INSTANCE,Env:JR_PORT_BASE,Env:JR_MIN_PORT,Env:JR_MAX_PORT -ErrorAction SilentlyContinue
Remove-Item Env:JR_PUBLIC_IP,Env:JR_RELAY_IP,Env:JR_SITE_DIR,Env:JR_CERT,Env:JR_KEY,Env:JR_TLS_NAME -ErrorAction SilentlyContinue
# 只复制 Windows 入口。源码模式依然使用原项目的业务代码。
$platform = Split-Path -Parent $PSScriptRoot
$copy = Join-Path $Tmp '部署/Windows'
if (!$env:JR_BUNDLE -and !$env:JOBS_DEPLOY_ROOT) {
    $env:JOBS_DEPLOY_ROOT = [IO.Path]::GetFullPath((Join-Path $platform '../..'))
}
[void][IO.Directory]::CreateDirectory((Split-Path -Parent $copy))
Copy-Item -LiteralPath $platform -Destination $copy -Recurse
$Deploy = Join-Path $copy 'Deploy.ps1/Deploy.ps1'
$Stop = Join-Path $copy 'Undeploy.ps1/Undeploy.ps1'
$Runner = $null
function Invoke-Entry([string]$Path,[string]$Action,[string]$Node='') {
    $extra = @()
    if ($Node) { $extra += "--instance=$Node" }
    & pwsh -NoProfile -File $Path --debug $Action @extra
    if ($LASTEXITCODE -ne 0) { throw "$Action 未通过" }
}
function Start-Node([string]$Node,[string]$PortBase) {
    $env:JR_PORT_BASE = if ($PortBase) { $PortBase } else { $null }
    try {
        return Start-Process pwsh -ArgumentList ('-NoProfile -File "' + $Deploy + '" --debug --instance=' + $Node) -WorkingDirectory $Tmp -PassThru
    } finally { Remove-Item Env:JR_PORT_BASE -ErrorAction SilentlyContinue }
}

function Wait-Node($Process,[string]$Node,[string]$Previous) {
    $nodeDir = "$env:JR_HOME/nodes/$Node"
    for ($i=0; $i -lt 120; ++$i) {
        if ($Process.WaitForExit(500)) { throw "$Node 部署进程提前退出" }
        if (!(Test-Path -LiteralPath "$nodeDir/debug/current")) { continue }
        try {
            $stream = [IO.File]::Open("$nodeDir/debug.lock",'Open','ReadWrite','None')
            $stream.Dispose()
        } catch { continue }
        $version = [IO.File]::ReadAllText("$nodeDir/debug/current")
        if ($version -ne $Previous) { return $version }
    }
    throw "$Node 启动超时"
}

function Test-Beta {
    Invoke-Entry $Deploy '--status' 'beta'
    if ([IO.File]::ReadAllText("$peer/current") -ne $peerVersion -or
        [IO.File]::ReadAllText("$peer/$peerVersion/run.json") -ne $identity -or
        (Get-FileHash -LiteralPath "$peer/$peerVersion/config.json").Hash -ne $checksum) {
        throw '乙节点身份、版本或配置发生变化'
    }
}

function Test-DualNodes {
    # 复用本轮默认实例的已验程序，命名节点仍由完整部署入口启动。
    $env:JR_BUNDLE = "$env:JR_HOME/debug/$current"
    $env:JR_RELAY_SHA256 = [IO.File]::ReadAllText("$env:JR_BUNDLE/jobs-relay.exe.sha256")
    $env:JR_MESH_SHA256 = [IO.File]::ReadAllText("$env:JR_BUNDLE/jobs-mesh.exe.sha256")
    Remove-Item Env:JR_PORT,Env:JR_API_PORT,Env:JR_TLS_PORT -ErrorAction SilentlyContinue
    $alpha=$beta=$null
    $baseB = $env:JR_TEST_NODE_B_BASE ?? '26500'
    try {
        foreach ($bad in 'alpha-','../bad','default','CON','') {
            & pwsh -NoProfile -File $Stop "--instance=$bad" --check 2>$null
            if (!$LASTEXITCODE) { throw '非法节点名被接受' }
        }
        $alpha = Start-Node 'alpha' ($env:JR_TEST_NODE_A_BASE ?? '26300')
        $oldVersion = Wait-Node $alpha 'alpha' ''
        $beta = Start-Node 'beta' $baseB
        $peerVersion = Wait-Node $beta 'beta' ''
        $peer = "$env:JR_HOME/nodes/beta/debug"
        $identity = [IO.File]::ReadAllText("$peer/$peerVersion/run.json")
        $checksum = (Get-FileHash -LiteralPath "$peer/$peerVersion/config.json").Hash
        $env:JR_INSTANCE = 'alpha'
        & pwsh -NoProfile -File $Stop --instance=beta --stop 2>$null
        if (!$LASTEXITCODE) { throw '名称冲突未拒绝' }
        Remove-Item Env:JR_INSTANCE
        $env:JR_PORT_BASE = $baseB
        & pwsh -NoProfile -File $Deploy --instance=alpha --check --offline *> "$Tmp/conflict.log"
        if (!$LASTEXITCODE -or [IO.File]::ReadAllText("$Tmp/conflict.log") -notmatch '冲突') { throw '端口冲突检查失败' }
        Remove-Item Env:JR_PORT_BASE
        Invoke-Entry $Deploy '--drain' 'alpha'
        Test-Beta
        Invoke-Entry $Deploy '--resume' 'alpha'
        $oldJob = $alpha
        $alpha = Start-Node 'alpha' ''
        $null = Wait-Node $alpha 'alpha' $oldVersion
        if (!$oldJob.WaitForExit(10000) -or [IO.File]::ReadAllText("$env:JR_HOME/nodes/alpha/debug/previous") -ne $oldVersion) {
            throw '甲节点未完成切换'
        }
        Invoke-Entry $Deploy '--status' 'alpha'
        Test-Beta
        Invoke-Entry $Stop '--backup' 'alpha'
        Invoke-Entry $Stop '--stop' 'alpha'
        if (!$alpha.WaitForExit(10000)) { throw '甲节点未停止' }
        Test-Beta
        Invoke-Entry $Stop '--stop' 'beta'
        if (!$beta.WaitForExit(10000)) { throw '乙节点未停止' }
        Write-Host '双节点回归通过，端口冲突已拒绝，乙节点版本、进程、配置和转发复验通过'
    } finally {
        Remove-Item Env:JR_PORT_BASE,Env:JR_INSTANCE -ErrorAction SilentlyContinue
        foreach ($node in 'alpha','beta') {
            & pwsh -NoProfile -File $Stop --debug "--instance=$node" --stop *> $null
        }
    }
}

try {
    Invoke-Entry $Deploy '--check'
    if (Test-Path -LiteralPath $env:JR_HOME) { throw '体检写入了目录' }
    $Runner = Start-Process pwsh -ArgumentList ('-NoProfile -File "' + $Deploy + '" --debug') -WorkingDirectory $Tmp -PassThru
    for ($i = 0; $i -lt 900; $i++) {
        if (Test-Path -LiteralPath "$env:JR_HOME/debug/current") { break }
        if ($Runner.WaitForExit(1000)) { throw '部署进程提前退出' }
    }
    Invoke-Entry $Deploy '--status'
    Invoke-Entry $Deploy '--drain'
    foreach ($entry in $Deploy,$Stop) {
        $draining = Invoke-Entry $entry '--status'
        if ($draining -cne '{"draining":true,"active":0}') { throw '排空状态检查失败' }
    }
    Invoke-Entry $Deploy '--resume'
    Invoke-Entry $Stop '--status'
    Invoke-Entry $Stop '--backup'
    Invoke-Entry $Stop '--stop'
    Invoke-Entry $Stop '--stop'
    if (!$Runner.WaitForExit(10000)) { throw '未退出' }
    $current = [IO.File]::ReadAllText("$env:JR_HOME/debug/current")
    $Runner = Start-Process pwsh -ArgumentList ('-NoProfile -File "' + $Deploy + '" --debug --restart') -WorkingDirectory $Tmp -PassThru
    for ($i=0; $i -lt 30; ++$i) {
        if ($Runner.WaitForExit(500)) { throw '重启提前退出' }
        $record = Get-Content -Raw -LiteralPath "$env:JR_HOME/debug/$current/run.json" | ConvertFrom-Json
        if (Get-Process -Id $record.pid -ErrorAction SilentlyContinue) {
            try {
                $stream=[IO.File]::Open("$env:JR_HOME/debug.lock",'Open','ReadWrite','None')
                $stream.Dispose()
                break
            } catch { continue }
        }
    }
    Invoke-Entry $Deploy '--status'
    if ([IO.File]::ReadAllText("$env:JR_HOME/debug/current") -ne $current) { throw '重启更换了版本' }
    Invoke-Entry $Stop '--stop'
    if (!$Runner.WaitForExit(10000)) { throw '重启后进程未退出' }
    Test-DualNodes
    Remove-Item -LiteralPath $Tmp -Recurse -Force
    Write-Host '部署回归通过'
} finally {
    if ($Runner -and !$Runner.HasExited) { Invoke-Entry $Stop '--stop' }
    if (Test-Path -LiteralPath $Tmp) { Write-Host "保留运行现场 $Tmp" }
}
