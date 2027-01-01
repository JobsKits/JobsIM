#Requires -Version 5.1
<#
.SYNOPSIS
    JobsIM WindowsOS 原生客户端开发构建入口
.DESCRIPTION
    默认只核对工程与 .NET SDK，不安装依赖、不更改系统设置。
    -Publish 调用 dotnet publish 并生成 win-x64 自包含目录与 ZIP。
    默认 Release，调试版传 -Configuration Debug。已还原时可传 -NoRestore。
    旧版本留在 Dist 的日期目录。普通用户直接解压成品运行 JobsIM.exe。
#>
[CmdletBinding(DefaultParameterSetName = 'Check')]
param(
    [Parameter(ParameterSetName = 'Check')][switch]$Check,
    [Parameter(ParameterSetName = 'Publish', Mandatory = $true)][switch]$Publish,
    [Parameter(ParameterSetName = 'Publish')][switch]$NoRestore,
    [Parameter(ParameterSetName = 'Publish')][ValidateSet('Release', 'Debug')][string]$Configuration = 'Release'
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-JobsSdk {
    $tool = Get-Command dotnet -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (!$tool -or $tool.Source -match '\\Microsoft\\WindowsApps\\') {
        throw '缺少 .NET 11 SDK。请通过 Microsoft 官方渠道准备开发环境。'
    }
    $version = & $tool.Source --version
    if ($LASTEXITCODE -ne 0 -or ($version -notmatch '^(\d+)\.') -or [int]$Matches[1] -lt 11) {
        throw '需要可运行的 .NET 11 或更新版本 SDK。'
    }
    Write-Host "开发环境就绪  .NET SDK $version" -ForegroundColor Green
    return $tool.Source
}

function Publish-JobsDesktop {
    param([string]$Tool, [string]$Project, [string]$Dist)
    $name = if ($Configuration -eq 'Debug') { 'JobsIM-win-x64-Debug' } else { 'JobsIM-win-x64' }
    $stage = Join-Path $Dist ([guid]::NewGuid().ToString('N'))
    $out = Join-Path $stage $name
    $zip = Join-Path $stage "$name.zip"
    $arguments = @('publish', $Project, '-c', $Configuration, '-r', 'win-x64', '--self-contained', 'true', '-o', $out)
    if ($NoRestore) { $arguments += '--no-restore' }
    & $Tool @arguments
    $result = $LASTEXITCODE
    if ($result -ne 0) { exit $result }
    foreach ($file in 'JobsIM.exe', 'JobsIM.dll', 'coreclr.dll', 'PresentationFramework.dll') {
        if ((Get-Item -LiteralPath (Join-Path $out $file)).Length -lt 1) { throw "产物不完整  $file" }
    }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [System.IO.Compression.ZipFile]::CreateFromDirectory($out, $zip, [System.IO.Compression.CompressionLevel]::Optimal, $true)
    $archive = [System.IO.Compression.ZipFile]::OpenRead($zip)
    try {
        if (!$archive.GetEntry("$name/JobsIM.exe") -and !$archive.GetEntry("$name\JobsIM.exe")) {
            throw '归档缺少 JobsIM.exe'
        }
    } finally { $archive.Dispose() }

    $backup = Join-Path $Dist ('Previous-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
    foreach ($item in $name, "$name.zip") {
        $target = Join-Path $Dist $item
        if (Test-Path -LiteralPath $target) {
            [void][System.IO.Directory]::CreateDirectory($backup)
            Move-Item -LiteralPath $target -Destination $backup
        }
        Move-Item -LiteralPath (Join-Path $stage $item) -Destination $Dist
    }
    [System.IO.Directory]::Delete($stage, $false)
    Write-Host "自包含客户端已生成  $Dist" -ForegroundColor Green
}

function Start-JobsBuild {
    $root = Split-Path -Parent $PSScriptRoot
    $project = Join-Path $root 'JobsIM.csproj'
    if (!(Test-Path -LiteralPath $project -PathType Leaf)) { throw '找不到同目录工程 JobsIM.csproj' }
    Push-Location -LiteralPath $root
    try {
        $tool = Get-JobsSdk
        if ($Publish) { Publish-JobsDesktop $tool $project (Join-Path $root 'Dist') }
        else { Write-Host '已完成只读检查。传入 -Publish 可构建 WindowsOS x64 客户端。' }
    } finally { Pop-Location }
}

try { Start-JobsBuild }
catch { Write-Host $_.Exception.Message -ForegroundColor Red; exit 1 }
