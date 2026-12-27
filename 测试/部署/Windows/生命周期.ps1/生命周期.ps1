#requires -Version 7.4
# Created by Jobs on 2026年11月18日，星期三.
# Host-isolated function tests only; never launch, stop or undeploy a user instance.
[CmdletBinding()]
param([string]$ReportDirectory='')
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$Repo=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../../..'))
$source=Join-Path $Repo '部署/Windows/【Windows】部署.ps1/【Windows】部署.ps1'
$other=Join-Path $Repo '部署/Windows/【Windows】反部署.ps1/【Windows】反部署.ps1'
$errors=$null;$tokens=$null
$ast=[Management.Automation.Language.Parser]::ParseFile($source,[ref]$tokens,[ref]$errors)
if($errors.Count){throw ($errors|Out-String)}
foreach($node in $ast.FindAll({param($entry) $entry -is [Management.Automation.Language.FunctionDefinitionAst]},$false)){
    . ([ScriptBlock]::Create($node.Extent.Text))
}
$fixtureBase=if($IsWindows){[IO.Path]::GetTempPath()}else{Join-Path $HOME 'Library/Application Support/JobsIM/Regression/WindowsFunctionFixtures'}
$fixture=Join-Path $fixtureBase ('JobsIM-Windows-Undo-'+[Guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($fixture)|Out-Null
$results=[Collections.Generic.List[object]]::new()
$script:Action='run';$script:HostChatCleaningUp=$false
$script:QrBinary=''
$script:QrPage=''
$script:VerifiedQuickQROrigin=''
$script:VerifiedLanQROrigin=''
$script:DebugAdminCredentialsOrigin=''
$script:DeferDeploymentResults=$false;$script:DeploymentResultPrinted=$false;$script:DeploymentResultValues=[ordered]@{};$script:QuickRequested=$false;$script:ProductionAdminSetup=$null
$script:DeploymentProgress=$null;$script:Origin=$null;$script:Lock=$null;$script:NgrokCaRequested=$false;$script:LanHandoffDirectory='';$script:BindAddress='127.0.0.1';$script:FzfExecutable='';$script:Mode='local';$script:PublicURL='https://127.0.0.1:9443';$script:HttpsPort=9443;$script:RepoId='host-fixture';$script:ToolArch='amd64';$script:DatabaseURLs=@{};$script:Roles=@('identity','directory','conversation','message','media','control','sync','journal');$script:DataChoice='clear'
# Explicit host shims replace only Windows SID/ACL and process probes, not resource/undo/backup decisions.
function Get-CurrentOwnerSID{return 'HOST-FIXTURE-SID'}
# Actual host inode/uid/link metadata stands in for Windows FILE_ID_INFO/SID, which is never executed here.
if(!$IsWindows){
    function Get-ResourceIdentity([string]$Path){
        $value=& /usr/bin/stat -f '%d:%i|%u|%l' $Path
        if($LASTEXITCODE -ne 0){throw 'Host identity probe failed.'}
        $parts=([string]$value).Split('|');$item=Get-Item -LiteralPath $Path -Force
        if(!$item.PSIsContainer -and [long]$parts[2] -ne 1){throw 'Hard-linked host file refused.'}
        return [pscustomobject]@{objectId=$parts[0];ownerSid=$parts[1];links=$(if($item.PSIsContainer){1L}else{[long]$parts[2]});attributes=$(if($item.PSIsContainer){16}else{128})}
    }
}
$script:HostResourceIdentity=(Get-Item Function:\Get-ResourceIdentity).ScriptBlock
function Protect-Directory([string]$Directory){Assert-PlainPath $Directory;[IO.Directory]::CreateDirectory($Directory)|Out-Null}
function Require-Stopped{}
function Get-OwnedNats{return $null}
function Stop-Backend{}
function Stop-Nats{}
# SQL size metadata is explicit synthetic input; no host test connects to any PG server.
function Get-DatabaseBudgetBytes([string]$Role,[string]$OutputFile){return 64L}
function Test-Case([string]$Name,[scriptblock]$Body){
    try{& $Body;$results.Add([pscustomobject]@{name=$Name;status='passed'})}
    catch{$results.Add([pscustomobject]@{name=$Name;status='failed';error=$_.Exception.Message;position=$_.InvocationInfo.PositionMessage})}
}
function Assert-True([bool]$Value,[string]$Message){if(!$Value){throw $Message}}
function Assert-Rejected([scriptblock]$Body){$rejected=$false;try{& $Body}catch{$rejected=$true};if(!$rejected){throw 'Expected the protected action to reject.'}}
function New-FixtureState([string]$Name,[bool]$Existing=$false){
    $case=Join-Path $fixture $Name
    [IO.Directory]::CreateDirectory($case)|Out-Null
    $script:State=Join-Path $case 'instance';$script:Parent=$case;$script:Backups=Join-Path $case 'backups';$script:Recovery=Join-Path $case 'recovery';$script:StateInitialExisted=$Existing;$script:Origin=$null;$script:ExitStatus=0;$script:DataChoice='clear'
    [IO.Directory]::CreateDirectory($State)|Out-Null
    Initialize-Origin
    [IO.Directory]::CreateDirectory((Join-Path $State 'Application'))|Out-Null
    [IO.File]::WriteAllText((Join-Path $State 'Application/message.txt'),'fixture-message')
    Write-PrivateJson (Join-Path $State 'owner.json') @{project=$Repo;user='HOST-FIXTURE-SID'}
    Seal-Origin
}
Test-Case 'Windows shortcuts resolve a single matching action package' {
    $platform = Join-Path $Repo '部署/Windows'
    $packages = Get-ChildItem -LiteralPath $platform -Directory -Filter '*.ps1'
    $routes = @(
        @{launcher='【Windows】双击部署（快捷入口）.cmd'; marker='deployment.entry'; target=$source}
        @{launcher='【Windows】双击反部署（快捷入口）.cmd'; marker='undeployment.entry'; target=$other}
        @{launcher='【Windows】数据库数据归零.cmd'; marker='deployment.entry'; target=$source}
    )
    foreach ($route in $routes) {
        $launcher = Get-Content -LiteralPath (Join-Path $platform $route.launcher) -Raw
        $action = if ($route.launcher -eq '【Windows】数据库数据归零.cmd') { 'reset-database ' } else { '' }
        Assert-True ($launcher.Contains('%ProgramW6432%\PowerShell\7\pwsh.exe') -and
            $launcher.Contains('%ProgramFiles%\PowerShell\7\pwsh.exe') -and
            $launcher.Contains('%%~$PATH:P')) "PowerShell lookup differs for $($route.launcher)"
        Assert-True ($launcher.Contains('"%shortcut_engine%" -NoLogo -NoProfile -File "%shortcut_target%" ' + $action + '%*')) "Wrong command for $($route.launcher)"
        Assert-True ($launcher.Contains('if "%~1"=="" if not "%shortcut_result%"=="0" pause')) "An unattended failure can pause $($route.launcher)"
        $opposite = if ($route.marker -eq 'deployment.entry') { 'undeployment.entry' } else { 'deployment.entry' }
        Assert-True ($launcher.Contains('if exist "%%~fD\' + $route.marker + '"')) "Wrong action marker for $($route.launcher)"
        Assert-True ($launcher.Contains('if not exist "%%~fD\' + $opposite + '"')) "Conflicting markers accepted by $($route.launcher)"
        $targets = @(
            foreach ($package in $packages) {
                $scriptFile = Join-Path $package.FullName $package.Name
                if ((Test-Path -LiteralPath (Join-Path $package.FullName $route.marker) -PathType Leaf) -and
                    !(Test-Path -LiteralPath (Join-Path $package.FullName $opposite)) -and
                    (Test-Path -LiteralPath $scriptFile -PathType Leaf)) {
                    $scriptFile
                }
            }
        )
        Assert-True ($targets.Count -eq 1 -and $targets[0] -ceq $route.target) "Ambiguous or missing target for $($route.launcher)"
    }
}
Test-Case 'PowerShell pair parses and shares lifecycle with explicit deployment-only actions' {
    $right=Get-Content -LiteralPath $other -Raw
    $left=(Get-Content -LiteralPath $source -Raw).
        Replace("'run','host-run','stop','backup','reset-database','undeploy','help')][string]`$Action = 'run'", "'run','stop','backup','undeploy','help')][string]`$Action = 'undeploy'").
        Replace('check|plan|status|run|host-run|stop|backup|reset-database|undeploy', 'check|plan|status|run|stop|backup|undeploy').
        Replace('    if($Action -eq ''reset-database''){Reset-BusinessDatabases;return}'+"`n", '')
    Assert-True ($right -ceq $left) 'Pair bodies drifted.'
    $e=$null;$t=$null;[void][Management.Automation.Language.Parser]::ParseFile($other,[ref]$t,[ref]$e)
    Assert-True (!$e.Count) 'Undeployment parser failed.'
}
Test-Case 'A plan mode cannot change or misreport the instance of an operational command' {
    function Show-Introduction {}
    function Assert-StatePath { throw 'An invalid mode reached instance inspection.' }
    $Check=$false
    $Plan=$false
    foreach ($Mode in @('local','server')) {
        foreach ($Action in @('run','host-run','status','stop','backup','reset-database','undeploy')) {
            $message = try { Main; '' } catch { $_.Exception.Message }
            Assert-True ($message.StartsWith('-Mode') -and $message.Contains('-State')) "Unsafe or ambiguous -Mode for $Action."
        }
    }
}
Test-Case 'A moved repository or another edition cannot claim the old Windows instance' {
    New-FixtureState 'edition-ownership'
    $current = $Repo
    $receipts = @((Join-Path $State 'owner.json'),(Join-Path $State 'origin.json'))
    $before = (Get-FileHash -LiteralPath $receipts).Hash -join ','
    foreach ($Action in @('run','status','stop','backup','reset-database','undeploy')) {
        $Repo = $current
        Assert-Owner
        Assert-Rejected {
            function Get-CurrentOwnerSID { return 'OTHER-FIXTURE-SID' }
            Assert-Owner
        }
        foreach ($Repo in @((Split-Path $current -Parent),($current + '-other-edition'))) {
            Assert-Rejected { Assert-Owner }
        }
    }
    $after = (Get-FileHash -LiteralPath $receipts).Hash -join ','
    Assert-True ($before -ceq $after) 'The existing receipt was changed.'
}
Test-Case 'Cancelable database configuration and pending resets leave the old instance untouched' {
    $mainDefinition=$ast.Find({param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Main'},$true)
    # Exercise the actual Windows Main on the host with only its platform check and dependencies isolated.
    . ([ScriptBlock]::Create($mainDefinition.Extent.Text.Replace('$IsWindows','$true')))
    $Action='run';$Mode='';$Check=$false;$Plan=$false;$DatabaseRoute='managed';$PgBin=''
    $State=Join-Path $fixture 'pre-stop-database-configuration'
    $null=[IO.Directory]::CreateDirectory((Join-Path $State 'Application'))
    function Show-Introduction {}
    function Assert-StatePath {}
    function Initialize-HostChatState([switch]$ForRun) {}
    function Confirm-Action {}
    function Initialize-OwnedConsole {}
    function Select-RunMode {
        if ($scenario -eq 'sources') { throw 'Missing dependencies reached the optional reset menu.' }
    }
    function Assert-Owner {}
    function Assert-DeploymentSources {
        if ($scenario -eq 'sources') { throw 'fixture: missing source' }
    }
    function Select-DatabaseRoute {
        if ($scenario -eq 'route') { throw 'fixture: route canceled' }
    }
    function Select-PostgresTools { throw 'fixture: tools canceled' }
    function Request-HostStop { throw 'Requested a stop before database configuration was complete.' }
    foreach ($case in @(
        @{scenario='sources';message='fixture: missing source'},
        @{scenario='route';message='fixture: route canceled'},
        @{scenario='tools';message='fixture: tools canceled'},
        @{scenario='pending';message='数据库归零尚未全部完成*'}
    )) {
        $scenario=$case.scenario
        if ($scenario -eq 'pending') {
            [IO.File]::WriteAllText((Join-Path $State 'Application/database-reset.pending'),'fixture')
        }
        $message=try { Main; '' } catch { $_.Exception.Message }
        Assert-True ($message -like $case.message) "Unexpected outcome before acquiring the deployment: $message"
    }
}
Test-Case 'New managed clusters require PostgreSQL 19; legacy clusters use their physical major' {
    New-FixtureState 'postgres-major'
    Assert-True ((Get-RequiredPostgresMajor) -ceq '19') 'Fresh clusters should select PostgreSQL 19.'
    $business = Join-Path $State 'Postgres/business'
    $journal = Join-Path $State 'Postgres/journal'
    [IO.Directory]::CreateDirectory($business) | Out-Null
    [IO.Directory]::CreateDirectory($journal) | Out-Null
    [IO.File]::WriteAllText((Join-Path $business 'PG_VERSION'),'18')
    [IO.File]::WriteAllText((Join-Path $journal 'PG_VERSION'),'18')
    Assert-True ((Get-RequiredPostgresMajor) -ceq '18') 'Legacy clusters should select PostgreSQL 18.'
    [IO.File]::WriteAllText((Join-Path $journal 'PG_VERSION'),'19')
    Assert-Rejected { Get-RequiredPostgresMajor }
}
Test-Case 'An interrupted source lock publish stops a later backend build' {
    $module=Join-Path $fixture 'interrupted-module-publish'
    [IO.Directory]::CreateDirectory($module) | Out-Null
    Assert-BackendModuleUpdateComplete $module
    $guard=Join-Path $module '.jobsim-module-update'
    [IO.Directory]::CreateDirectory($guard) | Out-Null
    Assert-Rejected { Assert-BackendModuleUpdateComplete $module }
    Assert-True (Test-Path -LiteralPath $guard -PathType Container) 'A pending publish record was removed without verifying the module locks.'
}
Test-Case 'Web source and Node engine use the moved layout before the legacy one' {
    $Repo = Join-Path $fixture '迁移 Web 目录'
    $legacy = Join-Path $Repo '代码/项目代码/前端/Web'
    $current = Join-Path $Repo '代码/项目代码/项目代码/Web'
    [IO.Directory]::CreateDirectory($legacy) | Out-Null
    [IO.File]::WriteAllText((Join-Path $legacy 'package.json'), '{"engines":{"node":">=20.0.0"}}')
    Assert-True ((Resolve-WebSource) -ceq $legacy) 'The legacy Web layout was not recognized.'
    Assert-True ((Get-RequiredToolVersion node) -eq [version]'20.0.0') 'The legacy Node engine was not read.'
    [IO.Directory]::CreateDirectory($current) | Out-Null
    Assert-Rejected { Resolve-WebSource }
    [IO.File]::WriteAllText((Join-Path $current 'package.json'), '{"engines":{"node":">=22.0.0"}}')
    Assert-True ((Resolve-WebSource) -ceq $current) 'The current Web layout did not win.'
    Assert-True ((Get-RequiredToolVersion node) -eq [version]'22.0.0') 'The current Node engine was not read.'
}
Test-Case 'deployment source preflight rejects missing website assets without writing an instance' {
    $Repo=Join-Path $fixture '项目目录 源码'
    $State=Join-Path $fixture 'preflight-instance'
    $web=Join-Path $Repo '代码/项目代码/项目代码/Web'
    $backend=Join-Path $Repo '代码/项目代码/后端/Go'
    $website=Join-Path $Repo '官网'
    foreach ($folder in @($web,(Join-Path $backend 'cmd/jobsimd'),$website,(Join-Path $Repo '代码/项目依赖/JobsIMKits/代码/项目代码/Web'))) {
        [IO.Directory]::CreateDirectory($folder) | Out-Null
    }
    foreach ($file in @((Join-Path $web 'package.json'),(Join-Path $web 'package-lock.json'),(Join-Path $web 'vite.config.ts'),
        (Join-Path $backend 'go.mod'),(Join-Path $backend 'cmd/jobsimd/main.go'),(Join-Path $website 'index.html'),
        (Join-Path $Repo '代码/项目依赖/JobsIMKits/代码/项目代码/Web/JobsIMHostChat.js'))) {
        [IO.File]::WriteAllText($file, 'isolated test fixture')
    }
    Assert-Rejected { Assert-DeploymentSources }
    Assert-True (!(Test-Path -LiteralPath $State)) 'Failed preflight created instance state.'
    [IO.File]::WriteAllText((Join-Path $website 'style.css'), 'body {}')
    Assert-Rejected { Assert-DeploymentSources }
    foreach ($leaf in @('space.css','website.js','translations.js','diagram-viewport.js','page-jump.css',
        'page-jump.js','Stars.svg','Layers.svg','Globe.svg','earth.js')) {
        [IO.File]::WriteAllText((Join-Path $website $leaf), 'isolated asset')
    }
    $errorMessage=try { Assert-DeploymentSources } catch { $_.Exception.Message }
    Assert-True ($errorMessage.Contains('component-sites.mjs')) 'Missing site manifest was accepted.'
    [IO.File]::WriteAllText((Join-Path $website 'component-sites.mjs'), 'isolated manifest')
    foreach ($leaf in @('代码/项目依赖/JobsIMKits/官网/index.html','代码/项目依赖/JobsIMKits/官网/kit.svg','代码/项目依赖/JobsIMKits/官网/postcard.svg',
        '代码/项目依赖/JobsIMKits/官网/site.css','代码/项目依赖/JobsIMKits/官网/site.js','代码/项目依赖/JobsIMKits/官网/languages.js','代码/项目依赖/JobsIMKits/官网/report-help.js',
        '代码/项目依赖/JobsMobileDB/官网/Src/page.html.in','代码/项目依赖/JobsMobileDB/官网/public/site.css','代码/项目依赖/JobsMobileDB/官网/public/report-help.js','代码/项目依赖/JobsMobileDB/官网/public/Results/latest.json',
        '代码/项目依赖/JobsMobileDB/官网/Src/main.mjs','代码/项目依赖/JobsMobileDB/官网/Src/layers.mjs','代码/项目依赖/JobsMobileDB/官网/Src/languages.mjs',
        '代码/项目依赖/JobsMobileDB/官网/Src/measurement.mjs','代码/项目依赖/JobsMobileDB/代码/项目代码/Tests/Example.cpp','代码/项目依赖/JobsMobileDB/代码/项目代码/Tests/Support.hpp','代码/项目依赖/JobsMobileDB/代码/项目代码/Include/jmdb.h')) {
        $file=Join-Path $Repo $leaf
        if ($leaf.EndsWith('/index.html') -or $leaf.EndsWith('/JobsMobileDB/官网/Src/page.html.in')) {
            $errorMessage=try { Assert-DeploymentSources } catch { $_.Exception.Message }
            Assert-True ($errorMessage.Contains($file) -and !(Test-Path -LiteralPath $State)) "Missing site was accepted: $leaf"
        }
        [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($file)) | Out-Null
        [IO.File]::WriteAllText($file, 'isolated asset')
    }
    foreach ($platform in @('MacOS','Windows','Ubuntu','RockyLinux','AlibabaCloudLinux')) {
        $folder=Join-Path $Repo "部署/$platform"
        [IO.Directory]::CreateDirectory($folder) | Out-Null
        [IO.File]::WriteAllText((Join-Path $folder 'README.md'), 'isolated chart source')
    }
    $errorMessage=try { Assert-DeploymentSources } catch { $_.Exception.Message }
    Assert-True ($errorMessage -match 'Debian[/\\]README.md') 'Preflight must require the full platform documentation set.'
    $debian=Join-Path $Repo '部署/Debian'
    [IO.Directory]::CreateDirectory($debian) | Out-Null
    [IO.File]::WriteAllText((Join-Path $debian 'README.md'), 'isolated chart source')
    $errorMessage=try { Assert-DeploymentSources } catch { $_.Exception.Message }
    Assert-True ($errorMessage -match 'package-lock\.json.*npm ci') 'Preflight must explain how to refresh missing Web dependencies.'
    $package=Join-Path $web 'node_modules/mermaid/dist'
    [IO.Directory]::CreateDirectory($package) | Out-Null
    [IO.File]::WriteAllText((Join-Path $package 'mermaid.min.js'), 'isolated browser bundle')
    $errorMessage=try { Assert-DeploymentSources } catch { $_.Exception.Message }
    Assert-True ($errorMessage.Contains('Three.js') -and !(Test-Path -LiteralPath $State)) 'Missing Three.js dependency was accepted.'
    $three=Join-Path $Repo '代码/项目依赖/JobsMobileDB/官网/node_modules/three'
    [IO.Directory]::CreateDirectory($three) | Out-Null
    [IO.File]::WriteAllText((Join-Path $three 'package.json'), 'isolated manifest')
    [IO.File]::WriteAllText((Join-Path $three 'LICENSE'), 'isolated license')
    $db = Join-Path $Repo '代码/项目依赖/JobsMobileDB/代码/项目代码/Packages/Web'
    $link = Join-Path $web 'node_modules/@jobs/mobile-db'
    [IO.Directory]::CreateDirectory((Split-Path $link -Parent)) | Out-Null
    [IO.Directory]::CreateDirectory($db) | Out-Null
    function Connect-FixturePackage([string]$Target) {
        if ($IsWindows) {
            New-Item -ItemType Junction -Path $link -Target $Target | Out-Null
        } else {
            [IO.Directory]::CreateSymbolicLink($link, $Target) | Out-Null
        }
    }
    $errorMessage = try { Assert-DeploymentSources; '' } catch { $_.Exception.Message }
    Assert-True ($errorMessage.Contains('JobsMobileDB') -and $errorMessage.Contains($link)) 'Missing local package link was accepted.'
    Connect-FixturePackage $db
    $files = @(
        (Join-Path $web 'node_modules/typescript/bin/tsc')
        (Join-Path $web 'node_modules/vite/bin/vite.js')
        foreach ($name in @('package.json','index.mjs','index.d.ts','vite.cjs','vite.d.ts')) { Join-Path $db $name }
    )
    foreach ($file in $files) {
        $errorMessage = try { Assert-DeploymentSources; '' } catch { $_.Exception.Message }
        Assert-True ($errorMessage.Contains($file)) "Missing Web dependency was accepted: $file"
        [IO.Directory]::CreateDirectory((Split-Path $file -Parent)) | Out-Null
        [IO.File]::WriteAllText($file,'fixture')
    }
    Assert-DeploymentSources
    [IO.Directory]::Move($three,(Join-Path $web 'node_modules/three'))
    Assert-DeploymentSources
    [IO.File]::WriteAllText($files[0],'')
    Assert-Rejected { Assert-DeploymentSources }
    [IO.File]::WriteAllText($files[0],'fixture')
    [IO.Directory]::Delete($link)
    $otherEdition = Join-Path $fixture '另一期/JobsMobileDB/Packages/Web'
    [IO.Directory]::CreateDirectory($otherEdition) | Out-Null
    foreach ($item in [IO.Directory]::GetFiles($db)) {
        [IO.File]::Copy($item,(Join-Path $otherEdition ([IO.Path]::GetFileName($item))))
    }
    Connect-FixturePackage $otherEdition
    $errorMessage = try { Assert-DeploymentSources; '' } catch { $_.Exception.Message }
    Assert-True ($errorMessage.Contains('JobsMobileDB') -and $errorMessage.Contains($link)) 'An identical package from another edition was accepted.'
    [IO.Directory]::Delete($link)
    [IO.Directory]::CreateDirectory($link) | Out-Null
    Assert-Rejected { Assert-DeploymentSources }
    Assert-True (!(Test-Path -LiteralPath $State)) 'Passed preflight created instance state.'
}
Test-Case 'Web archive requires both component websites before publication' {
    New-FixtureState 'web-archive'
    $webRoot=Join-Path $State 'build'
    $runtime=Join-Path $State 'site'
    $candidate=Join-Path $webRoot 'candidate'
    $Node=Join-Path $webRoot 'node.exe'
    $Tar='fixture-tar'
    foreach ($leaf in @('index.html','frontend-build.json','website/index.html','website/style.css','website/space.css',
        'website/website.js','website/translations.js','website/diagram-viewport.js','website/page-jump.css','website/page-jump.js',
        'website/Stars.svg','website/Layers.svg','website/Globe.svg','website/earth.js','website/deployment-flowcharts.json',
        'website/architecture-flowcharts.json','website/mermaid.min.js','website/JobsIMKits/index.html','website/JobsIMKits/kit.svg',
        'website/JobsIMKits/postcard.svg','website/JobsIMKits/site.css','website/JobsIMKits/site.js','website/JobsIMKits/languages.js','website/JobsIMKits/report-help.js',
        'website/JobsMobileDB/index.html','website/JobsMobileDB/site.css','website/JobsMobileDB/report-help.js','website/JobsMobileDB/Results/latest.json',
        'website/JobsMobileDB/Dist/main.js','website/JobsMobileDB/Dist/layers.js','website/JobsMobileDB/Dist/THREE-LICENSE.txt',
        'website/JobsMobileDB/Dist/Example.cpp.txt','website/JobsMobileDB/Dist/Support.hpp.txt','website/JobsMobileDB/Dist/jmdb.h.txt')) {
        $file=Join-Path $candidate $leaf
        [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($file)) | Out-Null
        [IO.File]::WriteAllText($file,'isolated asset')
    }
    $npm=Join-Path $webRoot 'node_modules/npm/bin'
    [IO.Directory]::CreateDirectory($npm) | Out-Null
    [IO.File]::WriteAllText((Join-Path $npm 'npm-cli.js'),'isolated npm')
    [IO.Directory]::CreateDirectory((Join-Path $State 'Logs')) | Out-Null
    function Set-DeploymentPhase {}
    function Resolve-WebSource { return $webRoot }
    function Invoke-Tool([string]$Exe,[string[]]$Arguments) {
        if ($Exe -ceq $Tar) { [IO.File]::WriteAllText($Arguments[1], 'isolated archive') }
        else { Assert-True ($Exe -ceq $Node) 'Unexpected Web compiler.' }
    }
    $archive=Join-Path $webRoot 'frontend-web.tar.gz'
    foreach ($leaf in @('website/JobsIMKits/site.js','website/JobsMobileDB/Results/latest.json','website/JobsMobileDB/Dist/layers.js')) {
        $file=Join-Path $candidate $leaf
        [IO.File]::WriteAllText($file,'')
        $errorMessage=try { Build-Web $webRoot $runtime } catch { $_.Exception.Message }
        Assert-True ($errorMessage.Contains($leaf) -and !(Test-Path -LiteralPath $archive) -and !(Test-Path -LiteralPath $runtime)) "Invalid archive accepted: $leaf"
        [IO.File]::WriteAllText($file,'restored asset')
    }
    Build-Web $webRoot $runtime
    Assert-True ((Test-Path -LiteralPath $archive) -and (Test-Path -LiteralPath (Join-Path $runtime 'website/JobsMobileDB/Dist/main.js'))) 'Valid archive was not published.'
}
$webProbePaths=@('/','/admin/','/website/','/website/earth.js','/website/JobsIMKits/','/website/JobsMobileDB/',
    '/website/JobsIMKits/site.js','/website/JobsMobileDB/Dist/main.js','/website/JobsMobileDB/Dist/layers.js')
Test-Case 'verified Web page URLs are published together only after every strict probe' {
    New-FixtureState 'web-page-probes'
    $script:PublicURL='https://fixture.example:9443'
    $AccessMode='lan'
    $Curl='fixture curl'
    $script:HealthResolve=@('--resolve','fixture.example:9443:127.0.0.1')
    $routes=[Collections.Generic.List[string]]::new()
    $display=[Collections.Generic.List[string]]::new()
    $scriptResponse='302 text/html'
    $badRoute='/website/earth.js'
    $logs=Join-Path $State 'Logs'
    [IO.Directory]::CreateDirectory($logs)|Out-Null
    $log=Join-Path $logs 'frontend-build.log'
    function Write-DeploymentUrls([string]$Text,[string]$Style) {
        Assert-True ($Style -ceq '1') 'Verified page URL was not emphasized.'
        $display.Add($Text)
    }
    function Invoke-Tool([string]$Exe,[string[]]$Arguments,[switch]$CaptureUtf8) {
        Assert-True ($Exe -ceq $Curl -and $CaptureUtf8 -and $Arguments -contains '--cacert' -and
            $Arguments -contains (Join-Path $State 'TLS/ca.crt') -and $Arguments[-3] -ceq '--write-out' -and
            $Arguments -notcontains '--insecure') 'Web page probe dropped strict TLS or status handling.'
        $routes.Add($Arguments[-1])
        if ($Arguments[-1].EndsWith('.js')) {
            Assert-True ($Arguments[-2] -ceq '%{http_code} %{content_type}') 'The script probe must check the returned media type.'
            if ($Arguments[-1].EndsWith($badRoute)) { return $scriptResponse }
            return '200 application/javascript'
        }
        Assert-True ($Arguments[-2] -ceq '%{http_code}') 'Page status probe changed.'
        if ($Arguments[-1] -ceq ($PublicURL + $badRoute)) { return '404' }
        return '200'
    }
    Assert-Rejected { Write-PublishedWebEntries }
    Assert-True (!(Test-Path -LiteralPath $log) -and $routes.Count -eq 4 -and $display.Count -eq 0) 'A partial set of URLs was published.'
    $scriptResponse='200 text/html; charset=utf-8'
    foreach ($badRoute in $webProbePaths[3..8]) {
        $routes.Clear()
        Assert-Rejected { Write-PublishedWebEntries }
        Assert-True (!(Test-Path -LiteralPath $log) -and $display.Count -eq 0 -and
            $routes[-1] -ceq ($PublicURL + $badRoute)) "Unexpected publication or probe order: $badRoute"
    }
    $routes.Clear()
    $scriptResponse='200 text/javascript; charset=utf-8'
    Write-PublishedWebEntries
    $actual=@(Get-Content -LiteralPath $log)
    $expectedRoutes=$webProbePaths | ForEach-Object { $PublicURL + $_ }
    Assert-True (($routes -join ',') -ceq ($expectedRoutes -join ',') -and
        ($actual -join ',') -ceq "前端 Web：$PublicURL/,后端管理：$PublicURL/admin/,项目官网：$PublicURL/website/" -and
        ($display -join ',') -ceq ($actual -join ',')) 'Verified routes were not printed once with the correct labels.'
}
Test-Case 'Website opens after a desktop HTTPS trust warning and after a passing probe' {
    New-FixtureState 'website-desktop-trust'
    $script:Mode='local';$script:AccessMode='lan';$script:PublicURL='https://192.168.50.7:9443'
    $script:CaFingerprint='TEST:FINGERPRINT'
    Assert-True (!(Test-WebsiteDesktopHttps 'http://192.168.50.7:9443/website/')) 'Cleartext must not be used for the website probe.'
    $origin=$script:PublicURL
    $opened=[Collections.Generic.List[string]]::new()
    $probes=[Collections.Generic.List[string]]::new()
    $notice=[Collections.Generic.List[string]]::new()
    $trusted=$false
    function Test-WebsiteDesktopHttps([string]$Url) { $probes.Add($Url); return $trusted }
    function Start-Process { [CmdletBinding()]param([string]$FilePath); $opened.Add($FilePath) }
    function Write-DeploymentUrls([string]$Text) { $notice.Add($Text) }
    function Write-Host([string]$Object) { $notice.Add($Object) }
    Open-WebEntry '/website/'
    Assert-True ($opened.Count -eq 1 -and $opened[0] -ceq "$origin/website/" -and $probes[0] -ceq "$origin/website/" -and
        ($notice -join ' ') -match 'TLS[\\/]ca\.crt.*TEST:FINGERPRINT.*certmgr\.msc') 'Untrusted local website was not opened with its CA instructions.'
    $trusted=$true
    Open-WebEntry '/website/'
    Assert-True ($opened.Count -eq 2 -and $opened[1] -ceq "$origin/website/") 'Retry did not open the verified HTTPS website.'
}
Test-Case 'Debug admin credentials use the validated private receipt and only the local console' {
    New-FixtureState 'deployment-admin-console'
    $script:Mode='local';$script:AccessMode='lan'
    $script:PublicURL='https://192.168.50.7:9443';$script:DebugAdminCredentialsOrigin=''
    [IO.Directory]::CreateDirectory((Join-Path $State 'Logs')) | Out-Null
    [IO.Directory]::CreateDirectory((Join-Path $State 'Secrets')) | Out-Null
    $script:RolePort=18101
    $script:BackendEnvironment=@{JOBS_IM_DATABASE_URL='fixture-database'}
    $credentialFile=Join-Path $State 'Secrets/admin-bootstrap.json'
    $script:ExpectedDeploymentId='00000000-0000-4000-8000-000000000001'
    $fixtureSecret='ABCDEFGHIJKLMNOPQRSTUVWXYZ234567'
    $fixturePassword='Fx-_57'
    $bootstrap=@{deploymentId=$script:ExpectedDeploymentId;username='fixture-admin';password=$fixturePassword;
        totpSecret=$fixtureSecret;operationId='00000000-0000-4000-8000-000000000002'}
    [IO.File]::WriteAllText($credentialFile,($bootstrap | ConvertTo-Json))
    $calls=[Collections.Generic.List[string]]::new()
    $interactive=$true
    $denied=$false
    $credentialStatus='ready'
    function Test-InteractiveDeploymentConsole { return $interactive }
    function Get-HostChatPrivateFileIdentity([string]$Path,[long]$Limit) {
        Assert-True ($Path -ceq $credentialFile -and $Limit -eq 4096) 'Unexpected private receipt check.'
        if ($denied) { throw 'Fixture ACL rejected.' }
        $calls.Add('bootstrap')
    }
    function Invoke-Tool([string]$Exe,[string[]]$Arguments,[hashtable]$Environment,[switch]$CaptureUtf8) {
        Assert-True ($Exe -ceq (Join-Path $State 'Bin/JobsIMd.exe') -and
            ($Arguments -join '|') -ceq "--ensure-deployment-admin-file|$credentialFile|--deployment-mode|debug|--state-dir|$(Join-Path $State 'Application')|--internal-base-port|18101" -and
            $Environment.JOBS_IM_DATABASE_URL -ceq 'fixture-database' -and $CaptureUtf8) 'Admin was not requested without credential arguments from the instance binary.'
        $calls.Add('prepare')
        return @{status=$credentialStatus;username='fixture-admin';password=$fixturePassword} | ConvertTo-Json -Compress
    }
    function Write-PrivateDeploymentConsoleText([string]$Text,[string]$Style,[ConsoleColor]$Color) {
        Assert-True ($Text -ceq "管理员账户：fixture-admin`r`n管理员密码：$fixturePassword") 'The terminal received an invalid credential presentation.'
        $calls.Add('console')
    }
    $notice=(Write-DebugAdminCredentials 6>&1 | Out-String)
    Assert-True (($calls -join ',') -ceq 'prepare,bootstrap,console' -and !$notice.Contains($fixturePassword) -and !$notice.Contains($fixtureSecret)) 'Debug credentials escaped the local console.'
    $calls.Clear()
    Write-DebugAdminCredentials
    Assert-True ($calls.Count -eq 0) 'An unchanged admin card repeated credentials.'
    $script:AccessMode='quick'
    $script:PublicURL='https://fixture.trycloudflare.com'
    $script:VerifiedQuickQROrigin=''
    Write-DebugAdminCredentials
    Assert-True (($calls -join ',') -ceq 'prepare') 'An unverified tunnel printed credentials.'
    $calls.Clear()
    $script:VerifiedQuickQROrigin=$PublicURL
    $interactive=$false
    Write-DebugAdminCredentials
    $script:Mode='server'
    Write-DebugAdminCredentials
    Assert-True (($calls -join ',') -ceq 'prepare') 'Redirect or production exposed debug credentials or changed bootstrap behavior.'
    $calls.Clear()
    $script:Mode='local'
    $interactive=$true
    $notice=(Write-DebugAdminCredentials 6>&1 | Out-String)
    Write-DebugAdminCredentials
    Assert-True (($calls -join ',') -ceq 'prepare,bootstrap,console' -and !$notice.Contains($fixturePassword) -and !$notice.Contains($fixtureSecret)) 'Verified Quick did not print exactly once through the private console writer.'
    $script:AccessMode='lan'
    $script:PublicURL='https://192.168.50.7:9443'
    $credentialStatus='credentials-changed'
    $notice=(Write-DebugAdminCredentials 6>&1 | Out-String)
    Assert-True ($notice.Contains('请用当前账号和密码') -and !$notice.Contains('admin-bootstrap.json')) 'Existing administrators should use their current credentials.'
    $credentialStatus='ready'
    $denied=$true
    Assert-Rejected { Write-DebugAdminCredentials }
    $denied=$false
    $bootstrap.password='mismatched'
    [IO.File]::WriteAllText($credentialFile,($bootstrap | ConvertTo-Json))
    Assert-Rejected { Write-DebugAdminCredentials }
    Assert-True (!(Get-ChildItem -LiteralPath (Join-Path $State 'Logs') -File)) 'Debug credentials created a deployment log.'
}
Test-Case 'Admin browser prefill stays off-until-trusted and its fallback URL has no token' {
    New-FixtureState 'deployment-admin-prefill'
    $script:PublicURL='https://192.168.50.7:9443'
    $script:Mode='local';$script:AccessMode='lan';$script:CaFingerprint='TEST:FINGERPRINT'
    $origin=$script:PublicURL
    $token='abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQ'
    $trusted=$false
    $prefillFails=$false
    $credentialState='ready'
    $opens=[Collections.Generic.List[string]]::new()
    $receipts=[Collections.Generic.List[string]]::new()
    function Test-WebsiteDesktopHttps([string]$Url) {
        Assert-True ($Url -ceq "$origin/admin/") 'Probe included confidential fragment or wrong route.'
        return $trusted
    }
    function Get-DeploymentAdmin([string]$Origin,[switch]$VerifyOnly) {
        Assert-True $VerifyOnly 'Browser handoff must use the read-only administrator check.'
        $receipts.Add($Origin)
        return @{status=$credentialState;prefillToken=$token}
    }
    function Start-Process { [CmdletBinding()]param([string]$FilePath)
        $opens.Add($FilePath)
        if ($prefillFails -and $FilePath.Contains('#')) { throw "fixture error with private URL $FilePath" }
    }
    $null=Open-WebEntry '/admin/' 6>&1
    Assert-True ($opens.Count -eq 1 -and $opens[0] -ceq "$origin/admin/" -and $receipts.Count -eq 0) 'An untrusted admin page received a prefill attempt.'
    $trusted=$true
    Open-WebEntry '/admin/'
    Assert-True ($receipts[0] -ceq $origin -and $opens[1] -ceq "$origin/admin/#jobsim-admin=$token") 'Trusted deployment did not open the expected prefill.'
    $prefillFails=$true
    $notice=(Open-WebEntry '/admin/' 6>&1 | Out-String)
    $credentialState='managed-elsewhere'
    Open-WebEntry '/admin/'
    Assert-True ($opens.Count -eq 5 -and $opens[3] -ceq "$origin/admin/" -and $opens[4] -ceq "$origin/admin/" -and
        !$notice.Contains($token)) 'The manual fallback retained or displayed a token.'
}
Test-Case 'Production prints only the private enrollment data and reuses the setup link when opening' {
    New-FixtureState 'production-admin-enrollment'
    $script:Mode='server';$script:PublicURL='https://fixture.example.test';$script:ProductionAdminSetup=$null
    $token='fixture-production-token-48-character-unreleased'
    $seed='ABCDEFGHIJKLMNOPQRSTUVWXYZ234567'
    $calls=[Collections.Generic.List[string]]::new()
    function Test-InteractiveDeploymentConsole { return $true }
    function Get-DeploymentAdmin { throw 'Production requested default credentials.' }
    function Invoke-Tool([string]$Exe,[string[]]$Arguments,[hashtable]$Environment,[switch]$CaptureUtf8) {
        $calls.Add('prepare')
        Assert-True ($CaptureUtf8 -and $Arguments[0] -ceq '--prepare-production-admin' -and $Arguments[2] -ceq $script:PublicURL) 'Incorrect production setup command.'
        return (@{status='setup-required';setupToken=$token;totpSecret=$seed;username='production_admin'} | ConvertTo-Json)
    }
    function Show-AdminAuthenticatorQr([string]$Binding) {
        $calls.Add('qr')
        $data=$Binding | ConvertFrom-Json -AsHashtable
        Assert-True ($data.Count -eq 2 -and $data['username'] -ceq 'production_admin' -and $data['totpSecret'] -ceq $seed) 'QR received fields outside enrollment.'
        return $true
    }
    function Write-PrivateDeploymentConsoleText([string]$Text,[string]$Style,[ConsoleColor]$Color) {
        $calls.Add('manual')
        Assert-True ($Text.EndsWith($seed)) 'Manual enrollment uses the wrong seed.'
    }
    function Test-WebsiteDesktopHttps { return $true }
    function Start-Process { [CmdletBinding()]param([string]$FilePath); $calls.Add($FilePath) }
    $notice=(Write-ProductionAdminEnrollment 6>&1 | Out-String)
    Open-WebEntry '/admin/'
    Open-WebEntry '/admin/'
    $target=$script:PublicURL+'/admin/#jobsim-setup='+$token
    Assert-True (($calls -join '|') -ceq "prepare|qr|manual|$target|$target" -and
        !$notice.Contains($seed) -and !$notice.Contains($token)) 'Production setup regenerated its token or leaked its enrollment details into the log.'
    $script:ProductionAdminSetup=$null
}
Test-Case 'Report prints once and Enter opens the website and admin before the menu' {
    New-FixtureState 'deployment-summary-once'
    $script:Mode='local';$script:AccessMode='quick';$script:QuickRequested=$true
    $script:PublicURL='https://fixture.trycloudflare.com';$script:BindAddress='192.168.50.7'
    $script:DeploymentResultPrinted=$false;$script:DeploymentResultValues=[ordered]@{'Web 构建归档'='fixture-web.tar.gz'}
    $script:ExpectedDeploymentId='fixture';$script:CaFingerprint='FIXTURE';$script:TunnelProcess=$null
    $calls=[Collections.Generic.List[string]]::new()
    function Get-PublicDeploymentNetwork { return @{Address='192.0.2.1';Location='云南·昆明'} }
    function Write-JobsEnterChoiceText([string]$Text) { $calls.Add($Text) }
    function Write-DeploymentUrls([string]$Text,[string]$Style) { $calls.Add($Text) }
    function Test-LanHandoffDownloads { return $true }
    function Write-DebugAdminCredentials { $calls.Add('credentials') }
    function Write-AccessQR([string]$Address) { $calls.Add('frame '+$Address) }
    function New-AccessQR {
        $calls.Add('qr')
        $script:QrPage=Join-Path $State 'AccessQR/index.html'
    }
    function Test-AccessQRPage { return $true }
    function Open-AccessQRPage { $calls.Add('open-qr') }
    function Test-InteractiveDeploymentConsole { return $true }
    function Read-DeploymentMenuKey { $calls.Add('Enter'); return [ConsoleKey]::Enter }
    function Open-WebEntry([string]$Path) { $calls.Add($Path) }
    $selections=[Collections.Generic.Queue[string]]::new()
    foreach ($choice in @('qr','result','cancel','other','stop')) { $selections.Enqueue($choice) }
    function Select-KeyboardChoice([string[]]$Items,[string]$Header,[switch]$KeyboardOnly) {
        Assert-True ($KeyboardOnly -and $Items[0] -ceq 'result|返回部署结果' -and $Items -ccontains 'qr|打开网页二维码' -and $Header.Contains('Esc 返回部署结果')) 'Result return or QR launch is missing from the keyboard menu.'
        $calls.Add('menu')
        return $selections.Dequeue()
    }
    function Invoke-OtherDeploymentMenu { $calls.Add('Other back'); return 'back' }
    function Write-Host([string]$Text) { $calls.Add($Text) }
    Write-FinalDeploymentResults
    Write-FinalDeploymentResults
    Wait-InstanceSession ([pscustomobject]@{HasExited=$false;ExitCode=0}) -ConfirmFirstOpen
    $text=$calls -join ' '
    $links=@($calls | Where-Object { $_.StartsWith('https://fixture.trycloudflare.com') -or $_ -like '*-terminal.txt' -or $_ -ceq 'credentials' })
    Assert-True (($links -join '|') -ceq "$PublicURL/website/|$PublicURL/admin/|credentials|$PublicURL/") 'Cards repeated an address, changed order, or separated the local admin credentials from its address.'
    $adminQr=$calls.IndexOf("frame $PublicURL/admin/")
    Assert-True ($adminQr -gt 0 -and $calls[$adminQr+1] -ceq 'credentials') 'Credentials did not immediately follow the admin QR.'
    $expected='Enter|/website/|/admin/|menu|open-qr|menu|服务运行中。按回车重新打开运行菜单。|Enter|menu|服务运行中。按回车重新打开运行菜单。|Enter|menu|Other back|menu'
    Assert-True (($calls -match '━ 部署结果 ━').Count -eq 1 -and ($calls -match '^qr$').Count -eq 1 -and
        ($calls -match '^网页二维码：').Count -eq 1 -and ($calls -match '^open-qr$').Count -eq 1 -and
        $text.Contains('云南·昆明') -and $text.Contains('fixture-web.tar.gz') -and $text.Contains('局域网部署地址下载') -and
        ($calls[-14..-1] -join '|') -ceq $expected) 'Menu return repeated the report or browser opening, or Other did not return to the main menu.'
    $script:DeploymentResultPrinted=$false
}
Test-Case 'Windows prepares one mobile build source without launching devices and keeps Quick on LAN' {
    New-FixtureState 'mobile-device-forwarding'
    $Repo=Join-Path $fixture '移动端 (Windows) 项目'
    $Node='fixture-node.exe'
    $Action='run';$Mode='local';$BindAddress='192.168.50.77';$HttpsPort=9443
    $RunId='mobile-fixture'
    $helper=Join-Path $Repo '部署/公共组件/移动端联调/mobile.mjs'
    $calls=[Collections.Generic.List[string]]::new()
    $failed=''
    function Invoke-Capture([string]$Exe,[string[]]$Arguments,[int]$Seconds,[switch]$CaptureUtf8) {
        Assert-True ($CaptureUtf8 -and $Exe -ceq $Node -and $Arguments[0] -ceq $helper -and
            $Arguments[2] -ceq $Repo -and $Arguments[3] -ceq $State -and $Seconds -gt 0) 'Wrong Node, encoding, working tree or instance.'
        $calls.Add(($Arguments[1],$Arguments[4] -join '|'))
        if ($Arguments[1] -eq $failed) { return @{code=2;text=''} }
        return @{code=0;text='部署地址.json 信任证书.crt'}
    }
    $run=(Get-Command Run-Instance).Definition
    Assert-True ($run -match 'Write-FinalDeploymentResults\s+Publish-MobileDeployment\s+\$Lock.Dispose' -and
        $run.IndexOf('Publish-MobileDeployment') -gt $run.IndexOf('Publish-HostChatReady')) 'Mobile handoff must follow health checks outside host-run.'
    foreach ($AccessMode in @('lan','quick')) {
        $calls.Clear()
        $output=Publish-MobileDeployment 6>&1 | Out-String
        Assert-True (($calls -join ',') -ceq 'prepare|https://192.168.50.77:9443,send|all' -and
            $output.Contains('部署地址.json 信任证书.crt') -and $output.Contains('可手动运行 iOS、Android 或鸿蒙任一端')) 'A mobile build missed the verified LAN gateway, files or manual startup guidance.'
    }
    $calls.Clear();$failed='prepare'
    $output=Publish-MobileDeployment 3>&1 6>&1 | Out-String
    Assert-True ($calls.Count -eq 1 -and $output.Contains('未就绪') -and !$output.Contains('可手动运行')) 'Failed handoff reported readiness or forwarded stale data.'
    $calls.Clear();$failed='send'
    $output=Publish-MobileDeployment 3>&1 6>&1 | Out-String
    Assert-True ($output.Contains('可手动运行') -and $output.Contains('直传未完成')) 'Device availability should not decide build readiness.'
    $calls.Clear();$failed='';$Mode='server'
    Publish-MobileDeployment
    Assert-True (($calls -join ',') -ceq 'prepare|online') 'Online deployments attempted automatic device delivery.'
    $calls.Clear();$Mode='local';$AccessMode='loopback'
    Publish-MobileDeployment
    $Action='host-run';$AccessMode='lan'
    Publish-MobileDeployment
    Assert-True (!$calls.Count) 'Private or host-only sessions overwrote the mobile build source.'
    $Action='run'
    function Select-KeyboardChoice([string[]]$Items,[string]$Header,[switch]$AllowBack) {
        Assert-True ($AllowBack -and $Items.Count -eq 3 -and $Header.Contains('左方向键')) 'Mobile selector lost a platform or return navigation.'
        return $platform
    }
    foreach ($platform in @('android','harmony')) { Send-MobileDeploymentFiles }
    $platform='ios'
    $connection=Get-LanHandoffFile
    $ca=Join-Path $State 'TLS/ca.crt'
    foreach ($file in @($connection,$ca)) {
        [IO.Directory]::CreateDirectory((Split-Path $file -Parent)) | Out-Null
        [IO.File]::WriteAllText($file,'fixture public data')
    }
    $output=Send-MobileDeploymentFiles 6>&1 | Out-String
    Assert-True (($calls -join ',') -ceq 'send|android,send|harmony' -and $output.Contains($connection) -and $output.Contains($ca)) 'Resend lost a platform or used an unsupported Windows iOS transfer.'
}
Test-Case 'Windows clears only with an unchanged deployment receipt before removing it' {
    $Repo=Join-Path $fixture '移动端 (Windows) 撤回'
    [IO.Directory]::CreateDirectory((Join-Path $Repo '.jobsim-local/mobile')) | Out-Null
    New-FixtureState 'mobile-undeploy'
    $receipt=Join-Path $State 'frontend-build.json'
    Write-PrivateJson $receipt @{mode='debug';deploymentId='fixture'}
    Seal-Origin
    $calls=[Collections.Generic.List[string]]::new()
    function Find-InstalledHostChatTool { return 'fixture-node.exe' }
    function Invoke-Capture([string]$Exe,[string[]]$Arguments,[int]$Seconds,[switch]$CaptureUtf8) {
        $calls.Add(($Arguments -join '|'))
        Assert-True (Test-Path -LiteralPath $receipt) 'Deployment identity was removed before mobile cleanup.'
        return @{code=0;text=''}
    }
    $original=[IO.File]::ReadAllBytes($receipt)
    [IO.File]::WriteAllText($receipt,'changed')
    Assert-Rejected { Undeploy-Instance }
    Assert-True (!$calls.Count) 'An altered receipt authorized cleanup.'
    [IO.File]::WriteAllBytes($receipt,$original)
    Undeploy-Instance
    $helper=Join-Path $Repo '部署/公共组件/移动端联调/mobile.mjs'
    Assert-True (($calls -join ',') -ceq "$helper|clear|$Repo|$State" -and !(Test-Path -LiteralPath $receipt)) 'Did not clear the matching mobile receipt exactly once.'
}
Test-Case 'host chat allocates disjoint loopback service ports and rejects malformed layouts' {
    $script:Services=@('identity','directory','conversation','message','media','control','sync','journal','governance')
    $allocated = New-HostChatPortLayout @{}
    $ports = @(Get-HostChatPorts $allocated)
    Assert-True ($ports.Count -eq 13 -and $ports[4] -eq $allocated.roles -and $ports[12] -eq $allocated.roles+8) 'Layout does not include both PG clusters and all roles.'
    Assert-Rejected { Get-HostChatPorts @{schema=1;https=20000;business=20000;journal=20002;broker=20003;roles=20004} }
    Assert-Rejected { Get-HostChatPorts @{schema=1;https=20000;business=20001;journal=20002;broker=20003;roles=65530} }
    Assert-Rejected { Get-HostChatPorts @{schema=1;https='20000';business=20001;journal=20002;broker=20003;roles=20004} }
}
Test-Case 'host chat receipt cleanup is bound to the published file identity' {
    New-FixtureState 'host-chat-ready'
    function Get-HostChatPrivateFileIdentity([string]$Path,[long]$Limit){Get-ResourceIdentity $Path}
    $ready = Join-Path $State 'host-chat-ready.json'
    [IO.File]::WriteAllText($ready, 'test only')
    $script:HostChatReadyIdentity = Get-ResourceIdentity $ready
    $saved = $ready+'.prior'
    [IO.File]::Move($ready,$saved)
    [IO.File]::WriteAllText($ready, 'test only')
    Assert-Rejected { Remove-HostChatReady }
    Assert-True (Test-Path -LiteralPath $ready -PathType Leaf) 'Replacement ready file was removed.'
    [IO.File]::Delete($ready)
    [IO.File]::Move($saved,$ready)
    Remove-HostChatReady
    Assert-True (!(Test-Path -LiteralPath $ready)) 'Exact original ready file was not removed.'
}
Test-Case 'clear performs an actual local inverse and retains external backup/key files' {
    New-FixtureState 'clear'
    [IO.Directory]::CreateDirectory($Backups)|Out-Null;[IO.Directory]::CreateDirectory($Recovery)|Out-Null
    [IO.File]::WriteAllText((Join-Path $Backups 'old.cms'),'original-archive')
    [IO.File]::WriteAllText((Join-Path $Recovery 'key.pem'),'matching-key-fixture')
    Undeploy-Instance
    Assert-True (!(Test-Path -LiteralPath (Join-Path $State 'Application/message.txt'))) 'Owned business file was not removed.'
    Assert-True ((Test-Path -LiteralPath (Join-Path $State 'owner.json')) -and $script:ExitStatus -eq 2) 'Ownership proof/partial result was not retained.'
    Assert-True ((Get-Content -LiteralPath (Join-Path $Backups 'old.cms') -Raw) -ceq 'original-archive') 'Old backup changed.'
    Assert-True ((Get-Content -LiteralPath (Join-Path $Recovery 'key.pem') -Raw) -ceq 'matching-key-fixture') 'Recovery key changed.'
    $audit=@(Get-ChildItem -LiteralPath $Backups -Filter 'undeployment-*.json')
    Assert-True ($audit.Count -eq 1) 'Missing external inverse audit.'
    Assert-True ((Get-Content -LiteralPath $audit[0].FullName -Raw|ConvertFrom-Json).externalPostgreSQL -ceq 'retained-not-owned') 'External PG was falsely reported removed.'
}
Test-Case 'original empty directory survives inverse cleanup' {
    New-FixtureState 'empty-before' $true
    Undeploy-Instance
    Assert-True ((Test-Path -LiteralPath $State) -and (Test-Path -LiteralPath (Join-Path $State 'owner.json')) -and !(Test-Path -LiteralPath (Join-Path $State 'Application/message.txt'))) 'Original directory/proof was deleted or business was retained.'
}
Test-Case 'legacy state without origin refuses destructive cleanup' {
    New-FixtureState 'legacy'
    [IO.File]::Delete((Join-Path $State 'origin.json'))
    Assert-Rejected {Undeploy-Instance}
    Assert-True (Test-Path -LiteralPath (Join-Path $State 'Application/message.txt')) 'Legacy data was removed.'
}
Test-Case 'unknown resource added after seal blocks every removal' {
    New-FixtureState 'unknown'
    [IO.File]::WriteAllText((Join-Path $State 'unrelated.txt'),'keep')
    Assert-Rejected {Undeploy-Instance}
    Assert-True (Test-Path -LiteralPath (Join-Path $State 'Application/message.txt')) 'Known file removed before conflict gate.'
}
Test-Case 'changed owned file is preserved with original origin' {
    New-FixtureState 'changed'
    [IO.File]::WriteAllText((Join-Path $State 'Application/message.txt'),'later-user-change')
    Assert-Rejected {Undeploy-Instance}
    Assert-True ((Get-Content -LiteralPath (Join-Path $State 'Application/message.txt') -Raw) -ceq 'later-user-change') 'Later content lost.'
}
Test-Case 'symbolic directory and file resources refuse traversal' {
    New-FixtureState 'link'
    $outside=Join-Path $Parent 'outside';[IO.Directory]::CreateDirectory($outside)|Out-Null
    [IO.File]::WriteAllText((Join-Path $outside 'keep.txt'),'outside')
    New-Item -ItemType SymbolicLink -Path (Join-Path $State 'Application/redirect') -Target $outside|Out-Null
    Assert-Rejected {Get-ResourceSnapshot}
    Assert-True ((Get-Content -LiteralPath (Join-Path $outside 'keep.txt') -Raw) -ceq 'outside') 'Link escaped state.'
}
Test-Case 'missing original backup blocks interrupted inverse retry' {
    New-FixtureState 'lost-backup';$script:DataChoice='backup'
    $origin=Read-Origin
    Write-PrivateJson (Join-Path $State 'undo.json') @{originHash=$origin.snapshotHash;choice='backup';backup=(Join-Path $Backups 'missing.cms');backupHash='00';removed=@();status='removing'}
    Assert-Rejected {Undeploy-Instance}
    Assert-True (Test-Path -LiteralPath (Join-Path $State 'Application/message.txt')) 'Cleanup continued without its backup.'
}
Test-Case 'interrupted cleanup resumes only its unchanged remaining entries' {
    New-FixtureState 'resume'
    $origin=Read-Origin;$first=@($origin.snapshot|Where-Object{$_.type -eq 'file'})[0]
    [IO.File]::Delete((Join-Path $State $first.path))
    Write-PrivateJson (Join-Path $State 'undo.json') @{originHash=$origin.snapshotHash;choice='clear';backup='';backupHash='';removed=@($first.path);status='removing'}
    Undeploy-Instance
    Assert-True (!(Test-Path -LiteralPath (Join-Path $State 'Application/message.txt')) -and (Test-Path -LiteralPath (Join-Path $State 'owner.json')) -and $script:ExitStatus -eq 2) 'Retry did not finish its bounded business inverse.'
}
Test-Case 'source mutation during backup prevents all source cleanup' {
    New-FixtureState 'backup-race';$script:DataChoice='backup'
    function Backup-Instance([switch]$ForUndeploy){
        [IO.Directory]::CreateDirectory($Backups)|Out-Null;$archive=Join-Path $Backups 'verified.cms';[IO.File]::WriteAllText($archive,'verified-fixture')
        [IO.File]::WriteAllText((Join-Path $State 'Application/message.txt'),'changed-after-backup')
        return [pscustomobject]@{archive=$archive;sha256=(Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash}
    }
    Assert-Rejected {Undeploy-Instance}
    Assert-True ((Get-Content -LiteralPath (Join-Path $State 'Application/message.txt') -Raw) -ceq 'changed-after-backup') 'Changed source removed.'
    Assert-True (Test-Path -LiteralPath (Join-Path $Backups 'verified.cms')) 'Verified archive was discarded.'
}
Test-Case 'backup verification failure preserves source and creates no undo journal' {
    New-FixtureState 'backup-failed';$script:DataChoice='backup'
    function Backup-Instance([switch]$ForUndeploy){throw 'injected verification failure'}
    Assert-Rejected {Undeploy-Instance}
    Assert-True (Test-Path -LiteralPath (Join-Path $State 'Application/message.txt')) 'Source deleted on backup failure.'
    Assert-True (!(Test-Path -LiteralPath (Join-Path $State 'undo.json'))) 'Failed backup authorized a cleanup.'
}
Test-Case 'exclusive transaction lock rejects a concurrent writer' {
    New-FixtureState 'lock';Enter-Transaction
    try{Assert-Rejected {$second=[IO.File]::Open($LockPath,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None);$second.Dispose()}}
    finally{$Lock.Dispose();$script:Lock=$null}
}
Test-Case 'server configuration rejects credential and path confusion and preserves the external HTTPS port' {
    foreach($address in @('http://im.example.test:9443','https://user:secret@im.example.test:9443','https://im.example.test:9443/path','https://im.example.test:9443?token=x','https://127.0.0.1:9443','https://im.example.test:0','https://im.example.test:65536')){Assert-Rejected {Assert-ServerURL $address}}
    Assert-True ((Assert-ServerURL 'https://im.example.test:9443').Host -ceq 'im.example.test') 'Valid explicit server origin refused.'
    Assert-True ((Assert-ServerURL 'https://im.example.test:443').Port -eq 443) 'Valid external reverse proxy port refused.'
}
Test-Case 'asset wire contract rejects forged checksum and foreign release source' {
    Assert-Rejected {Convert-AssetRow "fzf`twindows`tamd64`t0.74.0`tfzf.zip`tbad`thttps://github.com/junegunn/fzf/releases/download/v0.74.0/fzf.zip`tzip" 'fzf'}
    Assert-Rejected {Convert-AssetRow ("fzf`twindows`tamd64`t0.74.0`tfzf.zip`t"+('a'*64)+"`thttps://evil.example/fzf.zip`tzip") 'fzf'}
    $value=Convert-AssetRow "postgres`twindows`tamd64`t18.7`t-`t-`t-`tunsupported" 'postgres'
    Assert-True ($value.kind -ceq 'unsupported') 'Unsupported platform must not fabricate an executable.'
}
Test-Case 'C# native process bridge compiles on host without executing Win32 calls' {
    $definition=$ast.FindAll({param($entry)$entry -is [Management.Automation.Language.StringConstantExpressionAst] -and $entry.Value.Contains('public static class JobsIMOwnedConsole')},$true)|Select-Object -First 1
    Add-Type -TypeDefinition $definition.Value
    Assert-True ($null -ne ('JobsIMOwnedConsole' -as [type])) 'Native bridge did not compile.'
}
Test-Case 'independent recovery journal and matching credentials survive clear and repeat inverse' {
    New-FixtureState 'journal-retained'
    [IO.Directory]::CreateDirectory((Join-Path $State 'Postgres/journal'))|Out-Null
    [IO.Directory]::CreateDirectory((Join-Path $State 'Postgres/business'))|Out-Null
    [IO.File]::WriteAllText((Join-Path $State 'Postgres/journal/control'),'independent-journal')
    [IO.File]::WriteAllText((Join-Path $State 'Postgres/journal.admin.password'),'matching-journal-secret-fixture')
    [IO.File]::WriteAllText((Join-Path $State 'Postgres/business/user-data'),'owned-business')
    Seal-Origin
    Undeploy-Instance
    Assert-True (!(Test-Path -LiteralPath (Join-Path $State 'Postgres/business'))) 'Owned business cluster was not removed.'
    Assert-True ((Get-Content -LiteralPath (Join-Path $State 'Postgres/journal/control') -Raw) -ceq 'independent-journal') 'Independent journal was removed.'
    Assert-True ((Get-Content -LiteralPath (Join-Path $State 'Postgres/journal.admin.password') -Raw) -ceq 'matching-journal-secret-fixture') 'Journal recovery credential removed.'
    Undeploy-Instance
}
Test-Case 'foreign owner and path-injected managed PG profiles are refused' {
    New-FixtureState 'pg-profile'
    [IO.Directory]::CreateDirectory((Join-Path $State 'Postgres'))|Out-Null
    Write-PrivateJson (Join-Path $State 'Postgres/journal.connection-profile.json') @{schema=1;route='managed';project='another-project';state=$State;bin=$fixture;businessPort=17432;journalPort=17433;urls=@{}}
    Assert-Rejected {Read-ManagedPgProfile}
}
Test-Case 'unknown transaction-lock file is a conflict and is never implicitly deleted' {
    New-FixtureState 'unknown-lock'
    [IO.File]::WriteAllText((Join-Path $State 'transaction.lock'),'not-our-current-sidecar-lock')
    Assert-Rejected {Undeploy-Instance}
    Assert-True ((Get-Content -LiteralPath (Join-Path $State 'transaction.lock') -Raw) -ceq 'not-our-current-sidecar-lock') 'Unrecorded legacy lock removed.'
}
Test-Case 'Yes does not bypass the independent destructive choice' {
    New-FixtureState 'cancel';$script:Yes=$true
    function Select-KeyboardChoice([string[]]$Items,[string]$Header){return 'cancel'}
    Assert-True (!(Confirm-Undeploy)) 'Yes bypassed cancellation.'
    Assert-True (Test-Path -LiteralPath (Join-Path $State 'Application/message.txt')) 'Cancellation changed data.'
}
Test-Case 'final undeploy confirmation requires an independent empty line even with Yes' {
    New-FixtureState 'final-confirmation';$script:Yes=$true
    function Select-KeyboardChoice([string[]]$Items,[string]$Header){if($Items[0] -like 'backup|*'){return 'backup'};return 'execute'}
    foreach($answer in @('YES',' ','cancel')){
        $script:confirmationFixture=$answer
        function Read-UndeployConfirmation{return $script:confirmationFixture}
        Assert-True (!(Confirm-Undeploy)) 'A nonempty final line authorized cleanup.'
    }
    function Read-UndeployConfirmation{return $null}
    Assert-True (!(Confirm-Undeploy)) 'EOF authorized cleanup.'
    function Read-UndeployConfirmation{return ''}
    Assert-True (Confirm-Undeploy) 'An explicit empty final line was refused.'
    Assert-True (Test-Path -LiteralPath (Join-Path $State 'Application/message.txt')) 'Confirmation itself mutated source.'
}
Test-Case 'same-byte file replacement and directory replacement both preserve all source' {
    foreach($kind in @('file','directory','state')){
        New-FixtureState ('identity-replace-'+$kind)
        $file=Join-Path $State 'Application/message.txt'
        $bytes=[IO.File]::ReadAllBytes($file)
        if($kind -eq 'file'){
            [IO.File]::Move($file,(Join-Path $Parent 'original-message'))
            [IO.File]::WriteAllBytes($file,$bytes)
        }elseif($kind -eq 'directory'){
            [IO.Directory]::Move((Join-Path $State 'Application'),(Join-Path $Parent 'original-application'))
            [IO.Directory]::CreateDirectory((Join-Path $State 'Application'))|Out-Null
            [IO.File]::WriteAllBytes($file,$bytes)
        }else{
            $old=Join-Path $Parent 'original-state';[IO.Directory]::Move($State,$old)
            Copy-Item -LiteralPath $old -Destination $State -Recurse
        }
        Assert-Rejected {Undeploy-Instance}
        Assert-True ([Convert]::ToHexString([IO.File]::ReadAllBytes($file)) -ceq [Convert]::ToHexString($bytes)) 'Same-byte replacement was deleted.'
        Assert-True (!(Test-Path -LiteralPath (Join-Path $State 'undo.json'))) 'Object replacement entered cleanup.'
    }
}
Test-Case 'owner and link-count drift reject actual undeploy before any deletion' {
    foreach($kind in @('owner','links')){
        New-FixtureState ('identity-drift-'+$kind)
        $script:identityDriftKind=$kind
        function Get-ResourceIdentity([string]$Path){
            $value=& $script:HostResourceIdentity $Path
            if($Path -ceq (Join-Path $State 'Application/message.txt')){
                if($script:identityDriftKind -eq 'owner'){$value.ownerSid='DIFFERENT-OWNER'}else{$value.links=2L}
            }
            return $value
        }
        Assert-Rejected {Undeploy-Instance}
        Assert-True (Test-Path -LiteralPath (Join-Path $State 'Application/message.txt')) 'Identity drift deleted source.'
        Remove-Item Function:\Get-ResourceIdentity
    }
}
Test-Case 'actual host hard link and identity-free legacy ledger both block cleanup' {
    New-FixtureState 'hardlink-identity'
    New-Item -ItemType HardLink -Path (Join-Path $Parent 'outside-hardlink') -Target (Join-Path $State 'Application/message.txt')|Out-Null
    Assert-Rejected {Undeploy-Instance}
    Assert-True (Test-Path -LiteralPath (Join-Path $State 'Application/message.txt')) 'Hard-linked file was deleted.'
    New-FixtureState 'legacy-no-identity'
    $origin=Read-Origin;$origin.PSObject.Properties.Remove('rootIdentity')
    Write-PrivateJson (Join-Path $State 'origin.json') $origin
    Assert-Rejected {Undeploy-Instance}
    Assert-True (Test-Path -LiteralPath (Join-Path $State 'Application/message.txt')) 'Identity-free ledger authorized cleanup.'
}
Test-Case 'Windows object identity bridge compiles without executing native APIs' {
    Initialize-ResourceIdentity
    Assert-True ($null -ne ('JobsIMResourceIdentity' -as [type])) 'File identity bridge did not compile.'
}
Test-Case 'Quick tunnel launch has empty session config and explicit trusted origin CA/SAN' {
    New-FixtureState 'tunnel-arguments'
    [IO.Directory]::CreateDirectory((Join-Path $State 'Secrets'))|Out-Null
    [IO.Directory]::CreateDirectory((Join-Path $State 'Logs'))|Out-Null
    $script:Cloudflared=Join-Path $Parent 'cloudflared-fixture.exe';[IO.File]::WriteAllText($Cloudflared,'not-executed')
    $script:captured=@()
    function Protect-SecretFile([string]$Path){Assert-PlainPath $Path}
    function Start-ConsoleProcess([string]$Executable,[string[]]$Arguments,[string]$Directory,[hashtable]$Environment){
        $script:captured=$Arguments
        $log=$Arguments[[Array]::IndexOf($Arguments,'--logfile')+1]
        [IO.File]::WriteAllText($log,'https://host-fixture.trycloudflare.com')
        return [pscustomobject]@{Id=999999;StartTime=[DateTime]::UtcNow;HasExited=$false}
    }
    $script:BindAddress='192.168.50.77'
    $attempt=Start-QuickTunnel
    Assert-True ($attempt.url -ceq 'https://host-fixture.trycloudflare.com') 'Tunnel did not use the current log address.'
    Assert-True ('--origin-ca-pool' -in $captured -and '--origin-server-name' -in $captured -and '--protocol' -in $captured -and 'http2' -in $captured -and '192.168.50.77' -in $captured -and 'https://192.168.50.77:9443' -in $captured) 'Missing origin CA/SAN verification.'
    Assert-True ('--no-tls-verify' -notin $captured) 'Tunnel verification was bypassed.'
    Assert-True ((Get-Content -LiteralPath (Join-Path $State 'Secrets/quick-session.yml') -Raw).Trim() -ceq '{}') 'Existing tunnel account config leaked into session.'
    $script:registrationWaits=0
    function Start-Sleep([int]$Milliseconds) {
        $script:registrationWaits++
        Add-Content -LiteralPath $attempt.log '2026-12-06T04:56:28Z INF Registered tunnel connection connIndex=0 protocol=http2'
    }
    Wait-QuickTunnelRegistration $attempt
    Assert-True ($script:registrationWaits -eq 1) 'The allocated URL was accepted before connector registration.'
    Set-Content -LiteralPath $attempt.log -Value $attempt.url
    $attempt.clock=[pscustomobject]@{Elapsed=[TimeSpan]::FromSeconds(45)}
    Assert-Rejected { Wait-QuickTunnelRegistration $attempt }
    Assert-True ($script:registrationWaits -eq 1) 'A connection was awaited beyond its startup budget.'
    $script:TunnelProcess=$null
}
Test-Case 'Quick public checks retry DNS and edge responses while enforcing TLS and deployment identity' {
    New-FixtureState 'quick-public-readiness'
    [IO.Directory]::CreateDirectory((Join-Path $State 'Logs'))|Out-Null
    $script:TunnelProcess=[pscustomobject]@{HasExited=$false}
    $script:Curl='fixture-curl'
    $origin='https://fixture.trycloudflare.com'
    $probes=[Collections.Generic.List[string]]::new()
    $script:sslFailure=$false
    $script:wrongIdentity=$false
    function Start-Sleep([int]$Milliseconds) {}
    function Invoke-Capture([string]$Exe,[string[]]$Arguments,[int]$Seconds,[hashtable]$Environment) {
        Assert-True ($Exe -ceq $Curl -and $Seconds -le 6 -and $Environment.Count -eq 3 -and
            $null -eq $Environment.CURL_CA_BUNDLE -and $Arguments[0] -ceq '--disable' -and
            $Arguments -contains '=https' -and $Arguments -notcontains '--insecure' -and
            $Arguments -notcontains '--cacert') 'Public probe lost system TLS validation or its timeout.'
        $probes.Add($Arguments[-1])
        if ($script:sslFailure) { return [pscustomobject]@{code=60;text='000'} }
        if ($probes.Count -eq 1) { return [pscustomobject]@{code=6;text='000'} }
        if ($probes.Count -eq 2) { return [pscustomobject]@{code=0;text='530'} }
        $identity=if ($script:wrongIdentity) { 'another-instance' } else { 'fixture-deployment' }
        $output=$Arguments[[Array]::IndexOf($Arguments,'--output')+1]
        [IO.File]::WriteAllText($output,(@{deploymentId=$identity}|ConvertTo-Json))
        return [pscustomobject]@{code=0;text='200'}
    }
    Wait-QuickPublicOrigin $origin 'fixture-deployment'
    Assert-True (($probes -join ',') -ceq "$origin/api/health,$origin/api/health,$origin/api/health,$origin/api/bootstrap") 'Transient public failure skipped retries or bootstrap.'
    $script:sslFailure=$true
    Assert-Rejected { Wait-QuickPublicOrigin $origin 'fixture-deployment' }
    Assert-True ($probes.Count -eq 5) 'A certificate failure was retried.'
    $script:sslFailure=$false
    $script:wrongIdentity=$true
    Assert-Rejected { Wait-QuickPublicOrigin $origin 'fixture-deployment' }
    Assert-True ($probes.Count -eq 7) 'A mismatched public instance was retried or published.'
    $script:TunnelProcess=$null
}
Test-Case 'encrypted backup decrypts to identical bytes and retains its matching external key' {
    New-FixtureState 'cms-backup'
    $script:OpenSSL=(Get-Command openssl -CommandType Application|Select-Object -First 1).Source
    $script:Tar=(Get-Command tar -CommandType Application|Select-Object -First 1).Source
    $script:PgDump='fixture-pg-dump';$script:PgRestore='fixture-pg-restore';$script:NatsStore=Join-Path $State 'Application/JetStream'
    $nativeTool=(Get-Command Invoke-Tool).ScriptBlock
    function Database-Environment([string]$Role){return 'postgresql://fixture:fixture@127.0.0.1:1/fixture'}
    function Invoke-Tool([string]$Exe,[string[]]$Arguments,[hashtable]$Environment=@{},[string]$OutputFile='',[string]$WorkingDirectory=$Repo){
        if($Exe -ceq 'fixture-pg-dump'){
            $target=($Arguments|Where-Object{$_.StartsWith('--file=')}).Substring(7)
            [IO.File]::WriteAllText($target,'explicit synthetic PG fixture; real pg_dump is not being tested');return
        }
        if($Exe -ceq 'fixture-pg-restore'){[IO.File]::WriteAllText($OutputFile,'explicit injected pg_restore list');return}
        & $nativeTool $Exe $Arguments $Environment $OutputFile $WorkingDirectory
    }
    $result=Backup-Instance -ForUndeploy
    Assert-True ((Get-FileHash -LiteralPath $result.archive -Algorithm SHA256).Hash -ceq $result.sha256) 'Encrypted archive not bound to its bytes.'
    Assert-True ((Get-FileHash -LiteralPath $result.recoveryKey -Algorithm SHA256).Hash -ceq $result.recoveryKeyHash) 'Matching key not bound to archive verification.'
    Assert-True (Test-Path -LiteralPath (Join-Path $State 'Application/message.txt')) 'Operational backup removed source.'
}
Test-Case 'server certificate SAN and matching key are checked before copying originals' {
    New-FixtureState 'server-tls'
    $script:OpenSSL=(Get-Command openssl -CommandType Application|Select-Object -First 1).Source
    $input=Join-Path $Parent 'input-certificates';Protect-Directory $input
    $ca=Join-Path $input 'ca.crt';$key=Join-Path $input 'ca.key';$server=Join-Path $input 'server.crt';$serverKey=Join-Path $input 'server.key';$csr=Join-Path $input 'server.csr';$ext=Join-Path $input 'server.ext'
    Invoke-Tool $OpenSSL @('req','-x509','-newkey','rsa:2048','-nodes','-days','7','-keyout',$key,'-out',$ca,'-subj','/CN=JobsIM Host Fixture CA','-addext','basicConstraints=critical,CA:TRUE','-addext','keyUsage=critical,keyCertSign,cRLSign','-addext','subjectKeyIdentifier=hash')
    Invoke-Tool $OpenSSL @('req','-new','-newkey','rsa:2048','-nodes','-keyout',$serverKey,'-out',$csr,'-subj','/CN=im.example.test')
    [IO.File]::WriteAllText($ext,"subjectAltName=DNS:im.example.test`nbasicConstraints=critical,CA:FALSE`nkeyUsage=critical,digitalSignature,keyEncipherment`nextendedKeyUsage=serverAuth`nsubjectKeyIdentifier=hash`nauthorityKeyIdentifier=keyid,issuer`n")
    Invoke-Tool $OpenSSL @('x509','-req','-in',$csr,'-CA',$ca,'-CAkey',$key,'-CAcreateserial','-days','7','-out',$server,'-extfile',$ext)
    $saved=@{};foreach($name in @('JOBS_IM_SERVER_CA_FILE','JOBS_IM_SERVER_CERT_FILE','JOBS_IM_SERVER_KEY_FILE')){$saved[$name]=[Environment]::GetEnvironmentVariable($name)}
    try{
        $env:JOBS_IM_SERVER_CA_FILE=$ca;$env:JOBS_IM_SERVER_CERT_FILE=$server;$env:JOBS_IM_SERVER_KEY_FILE=$serverKey
        $tls=Join-Path $State 'TLS';Protect-Directory $tls
        function Protect-SecretFile([string]$Path){Assert-PlainPath $Path}
        $script:PublicURL='https://wrong.example.test:9443'
        Assert-Rejected {Prepare-ServerTLS $tls}
        Assert-True (@(Get-ChildItem -LiteralPath $tls -Force).Count -eq 0) 'SAN failure changed the destination.'
        $script:PublicURL='https://im.example.test:9443';$before=(Get-FileHash -LiteralPath $serverKey -Algorithm SHA256).Hash
        Prepare-ServerTLS $tls
        Assert-True ((Get-FileHash -LiteralPath (Join-Path $tls 'server.key') -Algorithm SHA256).Hash -ceq $before) 'Copied key differs from its explicit source.'
        Assert-True ((Get-FileHash -LiteralPath $serverKey -Algorithm SHA256).Hash -ceq $before) 'Original server key changed.'
    }finally{foreach($name in $saved.Keys){[Environment]::SetEnvironmentVariable($name,$saved[$name],'Process')};$script:PublicURL='https://127.0.0.1:9443'}
}
Test-Case 'an existing external-data instance cannot silently switch to a new managed database' {
    New-FixtureState 'no-implicit-database-switch'
    [IO.File]::WriteAllText((Join-Path $State 'Application/instance.json'),'existing-instance-marker')
    function Select-KeyboardChoice([string[]]$Items,[string]$Header){return 'managed'}
    Assert-Rejected {Select-DatabaseRoute}
    Assert-True ((Get-Content -LiteralPath (Join-Path $State 'Application/instance.json') -Raw) -ceq 'existing-instance-marker') 'Existing instance data was replaced.'
    Assert-True (!(Test-Path -LiteralPath (Join-Path $State 'Postgres'))) 'A new cluster was created for an existing external instance.'
}
Test-Case 'clear preserves the exact instance secret, TLS, Secrets, journal and owner while removing other owned business bytes' {
    New-FixtureState 'all-recovery-material'
    $protected=@{
        'Application/instance.json'='{"deploymentId":"synthetic-deployment","secret":"synthetic-32-byte-identity-fixture"}'
        'TLS/ca.key'='synthetic-trust-key'
        'Secrets/operator.key'='synthetic-operator-key'
        'JournalDatabase/control'='synthetic-independent-journal'
    }
    foreach($relative in $protected.Keys){$target=Join-Path $State $relative;[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))|Out-Null;[IO.File]::WriteAllText($target,$protected[$relative])}
    [IO.Directory]::CreateDirectory((Join-Path $State 'Bin'))|Out-Null;[IO.File]::WriteAllText((Join-Path $State 'Bin/JobsIMd.exe'),'synthetic-owned-program')
    Seal-Origin
    Undeploy-Instance
    foreach($relative in $protected.Keys){Assert-True ((Get-Content -LiteralPath (Join-Path $State $relative) -Raw) -ceq $protected[$relative]) ('Recovery material changed: '+$relative)}
    Assert-True (!(Test-Path -LiteralPath (Join-Path $State 'Application/message.txt')) -and !(Test-Path -LiteralPath (Join-Path $State 'Bin'))) 'Owned business/program bytes were not removed.'
    Assert-True ((Test-Path -LiteralPath (Join-Path $State 'owner.json')) -and $script:ExitStatus -eq 2) 'Partial result/ownership proof is missing.'
    Assert-Rejected {Initialize-Origin}
}
Test-Case 'Quick descriptor uses system edge trust and direct descriptor retains its own CA contract' {
    $bootstrap=[pscustomobject]@{deploymentId='synthetic-deployment';protocolVersion='1'}
    try{
        $script:Mode='local';$script:AccessMode='quick';$script:PublicURL='https://synthetic.trycloudflare.com'
        $quick=New-ConnectionDescriptor $bootstrap 'origin-fixture-fingerprint'
        Assert-True ($quick.tlsTrust -ceq 'system' -and !$quick.ContainsKey('caSha256') -and $quick.originCaSha256 -ceq 'origin-fixture-fingerprint') 'Private origin CA was exposed as edge trust.'
        $script:Mode='server';$script:PublicURL='https://im.example.test:9443'
        $direct=New-ConnectionDescriptor $bootstrap 'direct-fixture-fingerprint'
        Assert-True ($direct.caSha256 -ceq 'direct-fixture-fingerprint' -and $direct.tlsTrust -ceq 'instance-ca' -and !$direct.ContainsKey('originCaSha256')) 'Direct CA descriptor contract changed.'
    }finally{$script:Mode='local';$script:AccessMode='loopback';$script:PublicURL='https://127.0.0.1:9443'}
}
Test-Case 'real Undeploy to Backup chain rejects a missing broker receipt before archive or deletion' {
    New-FixtureState 'broker-proof-failure';$script:DataChoice='backup'
    $script:OpenSSL=(Get-Command openssl -CommandType Application|Select-Object -First 1).Source;$script:Tar=(Get-Command tar -CommandType Application|Select-Object -First 1).Source
    $script:NatsStore=Join-Path $State 'Application/JetStream';[IO.Directory]::CreateDirectory($NatsStore)|Out-Null
    $script:PgDump='/usr/bin/false';$script:PgRestore='/usr/bin/false';Seal-Origin
    Assert-Rejected {Undeploy-Instance}
    Assert-True (Test-Path -LiteralPath (Join-Path $State 'Application/message.txt')) 'Broker proof failure removed source.'
    Assert-True (@(Get-ChildItem -LiteralPath $Backups -Filter '*.cms').Count -eq 0) 'Broker proof failure reached encryption.'
    Assert-True (!(Test-Path -LiteralPath (Join-Path $State 'undo.json'))) 'Broker proof failure committed undo responsibility.'
}
Test-Case 'native failing dump exit propagates through actual Undeploy and preserves source' {
    New-FixtureState 'dump-failure';$script:DataChoice='backup'
    $script:OpenSSL=(Get-Command openssl -CommandType Application|Select-Object -First 1).Source;$script:Tar=(Get-Command tar -CommandType Application|Select-Object -First 1).Source
    $script:NatsStore=Join-Path $State 'Application/JetStream';$script:PgDump=(Get-Command false -CommandType Application|Select-Object -First 1).Source;$script:PgRestore=$PgDump
    function Database-Environment([string]$Role){return 'postgresql://fixture:fixture@127.0.0.1:1/fixture'}
    Assert-Rejected {Undeploy-Instance}
    Assert-True (Test-Path -LiteralPath (Join-Path $State 'Application/message.txt')) 'Dump nonzero exit removed source.'
    Assert-True (@(Get-ChildItem -LiteralPath $Backups -Filter '*.cms').Count -eq 0) 'Dump failure reached encryption.'
}
Test-Case 'native failing restore-list exit propagates through actual Undeploy before archive' {
    New-FixtureState 'restore-list-failure';$script:DataChoice='backup'
    $script:OpenSSL=(Get-Command openssl -CommandType Application|Select-Object -First 1).Source;$script:Tar=(Get-Command tar -CommandType Application|Select-Object -First 1).Source
    $script:NatsStore=Join-Path $State 'Application/JetStream';$script:PgDump='fixture-dump-only';$script:PgRestore=(Get-Command false -CommandType Application|Select-Object -First 1).Source
    $nativeTool=(Get-Command Invoke-Tool).ScriptBlock
    function Database-Environment([string]$Role){return 'postgresql://fixture:fixture@127.0.0.1:1/fixture'}
    function Invoke-Tool([string]$Exe,[string[]]$Arguments,[hashtable]$Environment=@{},[string]$OutputFile='',[string]$WorkingDirectory=$Repo){
        if($Exe -ceq 'fixture-dump-only'){$target=($Arguments|Where-Object{$_.StartsWith('--file=')}).Substring(7);[IO.File]::WriteAllText($target,'explicit synthetic dump bytes');return}
        & $nativeTool $Exe $Arguments $Environment $OutputFile $WorkingDirectory
    }
    Assert-Rejected {Undeploy-Instance}
    Assert-True (Test-Path -LiteralPath (Join-Path $State 'Application/message.txt')) 'Restore-list nonzero exit removed source.'
    Assert-True (@(Get-ChildItem -LiteralPath $Backups -Filter '*.cms').Count -eq 0) 'Restore-list failure reached encryption.'
}
Test-Case 'backup completeness requires broker plus all eight dump/list pairs and rejects duplicate or escaping members' {
    New-FixtureState 'archive-required-set'
    $required=@('broker-manifest.json','database-connections.json','backup-files.sha256.json')
    foreach($role in $Roles){$required+=@(($role+'.dump'),($role+'.list'))}
    $manifest=Join-Path $Parent 'decoded.manifest'
    [IO.File]::WriteAllLines($manifest,@($required|Where-Object{$_ -ne 'broker-manifest.json'}))
    Assert-Rejected {Assert-BackupManifest $manifest $required}
    [IO.File]::WriteAllLines($manifest,$required);Assert-BackupManifest $manifest $required
    [IO.File]::WriteAllLines($manifest,($required+@('journal.dump')));Assert-Rejected {Assert-BackupManifest $manifest $required}
    [IO.File]::WriteAllLines($manifest,($required+@('../outside')));Assert-Rejected {Assert-BackupManifest $manifest $required}
}
Test-Case 'local mode selects LAN without public confirmation or cloudflared preparation' {
    New-FixtureState 'lan-default';$script:Mode='';$script:ExplicitState=$true;$script:selectionCount=0;$script:ActiveBackend=$null;$script:TunnelProcess=$null
    $script:RolePort=18101;$script:RoleLast=18109;$script:NatsPort=4222;$script:NatsUrl='nats://127.0.0.1:4222'
    $script:NatsMaxFile=536870912;$script:NatsMaxMemory=33554432
    function Test-ToolCandidate([string]$Path,[string]$ToolName,[string]$Target=''){return $true}
    function Install-VerifiedTool($Asset){throw 'Local menu must not download in this explicit host fixture.'}
    function Get-WifiPrivateIPv4 { return '192.168.50.7' }
    function Invoke-OptionalDatabaseReset([string]$Context,[switch]$AllowBack) { return }
    function Select-KeyboardChoice([string[]]$Items,[string]$Header,[switch]$AllowBack){
        $script:selectionCount++
        if($selectionCount -eq 1){return 'local'}
        if($selectionCount -eq 2){return '192.168.50.7'}
        Assert-True (($Items -join ',') -ceq 'lan|局域网 IP（同网真机，默认）,quick|局域网 IP ＋ 临时 HTTPS 域名（Cloudflare Tunnel）') 'The debug access menu did not present just LAN and optional Tunnel.'
        return 'lan'
    }
    Select-RunMode
    Assert-True ($Mode -ceq 'local' -and $AccessMode -ceq 'lan' -and $selectionCount -eq 3 -and !$QuickRequested -and $PublicURL -ceq 'https://192.168.50.7:9443') 'LAN selection required optional public setup.'
    $script:ToolArch='amd64'
}
Test-Case 'frontend receipt requires exact instance identity and explicit verified endpoint port' {
    New-FixtureState 'frontend-build-receipt'
    [IO.Directory]::CreateDirectory((Join-Path $State 'Logs')) | Out-Null
    $id='5a0fe267-2362-413e-b85b-6b73b3ebd9fd'
    $display=[Collections.Generic.List[string]]::new()
    function Write-DeploymentUrls([string]$Text,[string]$Style) {
        Assert-True ($Style -ceq '1') 'Gateway URL was not emphasized.'
        $display.Add($Text)
    }
    Write-PrivateJson (Join-Path $State 'Application/instance.json') @{deploymentId=$id}
    Assert-Rejected { Write-FrontendBuildReceipt ([pscustomobject]@{deploymentId='1a0fe267-2362-413e-b85b-6b73b3ebd9fd'}) }
    $receipt=Join-Path $State 'frontend-build.json'
    Assert-True (!(Test-Path -LiteralPath $receipt)) 'Mismatched instance published build input.'
    $script:Mode='local';$script:PublicURL='https://192.168.50.7:9443'
    Write-FrontendBuildReceipt ([pscustomobject]@{deploymentId=$id})
    $debug=Get-Content -LiteralPath $receipt -Raw | ConvertFrom-Json
    Assert-True ($debug.mode -ceq 'debug' -and $debug.url -ceq $PublicURL) 'LAN origin was lost.'
    $script:Mode='server';$script:PublicURL='https://chat.example.test'
    Write-FrontendBuildReceipt ([pscustomobject]@{deploymentId=$id})
    $online=Get-Content -LiteralPath $receipt -Raw | ConvertFrom-Json
    Assert-True ($online.mode -ceq 'online' -and $online.url -ceq 'https://chat.example.test:443') 'Valid public default port was lost.'
    $output=Get-Content -LiteralPath (Join-Path $State 'Logs/frontend-build.log') -Raw
    Assert-True ($output.Contains('部署方式：正式上线') -and !$output.Contains([string][char]27)) 'Build log is not complete plain text.'
    Assert-True (($display -join ',') -ceq 'JobsIM HTTPS 网关：https://192.168.50.7:9443,JobsIM HTTPS 网关：https://chat.example.test:443') 'Each gateway must be presented once.'
    $script:Mode='local';$script:AccessMode='loopback';$script:PublicURL='https://127.0.0.1:9443'
}
Test-Case 'Quick start failure and late exit recover strict local origin while explicit retry can publish a new public origin' {
    New-FixtureState 'quick-recover';[IO.Directory]::CreateDirectory((Join-Path $State 'Logs'))|Out-Null;$script:Mode='local';$script:AccessMode='lan';$script:BindAddress='192.168.50.7';$script:Cloudflared='fixture-tool';$script:PublicURL='https://192.168.50.7:9443';$script:BackendArguments=@('fixture-only');$script:BackendEnvironment=@{};$script:ExpectedDeploymentId='fixture-deployment';$script:CaFingerprint='fixture-origin-ca';$script:TunnelProcess=$null;$script:ActiveBackend=[pscustomobject]@{HasExited=$false;ExitCode=0};$script:RecoveringTunnel=$false
    Write-PrivateJson (Join-Path $State 'bootstrap.json') @{deploymentId='fixture-deployment';protocolVersion='1'}
    $script:strictChecks=0;$script:qrRetired=0
    $script:rejectPublicPage=$false
    function Stop-Tunnel{if ($script:TunnelProcess) { $script:stoppedTunnels.Add($script:TunnelProcess.url) }}
    function Select-KeyboardChoice([string[]]$Options,[string]$Header){return 'public'}
    function Wait-QuickTunnelRegistration($Attempt) {
        Assert-True ($AccessMode -ceq 'quick' -and $script:lastProbeOrigin -ceq 'https://192.168.50.7:9443') 'Registration waited before switching and probing the restricted backend over strict LAN HTTPS.'
        Assert-True ($Attempt.url -ceq $PublicURL) 'Registration checked the wrong attempt.'
        $script:registeredForProbe=$true
    }
    function Wait-QuickPublicOrigin([string]$Origin,[string]$Id) {
        Assert-True ($script:registeredForProbe -and $Id -ceq 'fixture-deployment') 'Public probe started before registration or checked the wrong identity.'
        $script:probedOrigins.Add($Origin)
        if ($script:timeoutCount -gt 0) { $script:timeoutCount--; throw [TimeoutException]::new('fixture timeout') }
    }
    $script:probedOrigins=[Collections.Generic.List[string]]::new()
    $script:stoppedTunnels=[Collections.Generic.List[string]]::new()
    $script:timeoutCount=0
    function Resolve-QuickTool { return 'fixture-tool' }
    function Invoke-Capture([string]$Exe,[string[]]$Arguments,[int]$Seconds=30){return [pscustomobject]@{code=0;text='--url --config --origin-ca-pool --origin-server-name --no-autoupdate --protocol'}}
    $script:Curl='fixture-curl';$script:RunId='quick-resume-fixture';$script:HealthResolve=@()
    $script:LanHandoffDirectory=Split-Path (Get-LanHandoffFile) -Parent
    [IO.Directory]::CreateDirectory($script:LanHandoffDirectory)|Out-Null
    Write-PrivateJson (Get-LanHandoffFile) @{url=$PublicURL;caSha256=$CaFingerprint}
    function Invoke-Tool([string]$Exe,[string[]]$Arguments,[hashtable]$Environment=@{},[switch]$CaptureUtf8) {
        Assert-True ($Exe -ceq $Curl -and $CaptureUtf8 -and $Arguments[-1] -cin @($webProbePaths | ForEach-Object { $PublicURL + $_ })) 'Unexpected transport call during access recovery.'
        if ($AccessMode -eq 'quick' -and $script:rejectPublicPage) {
            $stateFile=Join-Path $State 'connection.json'
            if (Test-Path -LiteralPath $stateFile) {
                $prior=Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json -AsHashtable
                if ($prior.url -ceq $PublicURL) { $script:publishedBeforeVerification=$true }
            }
            return '502'
        }
        if ($Arguments[-1].EndsWith('.js')) { return '200 application/javascript' }
        return '200'
    }
    function Start-BackendProcess([string[]]$Arguments,[hashtable]$Environment){Write-PrivateJson (Join-Path $State 'bootstrap.json') @{deploymentId='fixture-deployment';protocolVersion='1'};return [pscustomobject]@{HasExited=$false;ExitCode=0}}
    $script:registeredForProbe=$false
    function Wait-BackendReady($Server,[string]$Origin=$script:PublicURL) {
        $script:strictChecks++
        $script:lastProbeOrigin=$Origin
        $script:registeredForProbe=$false
    }
    function New-AccessQR{}
    function Expire-AccessQR{$script:qrRetired++}
    $script:tunnelLaunches=0
    function Test-CloudflareNetwork { return $false }
    function Start-QuickTunnel { $script:tunnelLaunches++; throw 'explicit injected start failure' }
    Assert-True (!(Try-EnableQuick) -and $tunnelLaunches -eq 0) 'Failed network preflight reached launch.'
    function Test-CloudflareNetwork { return $true }
    Assert-True (!(Try-EnableQuick) -and $tunnelLaunches -eq 1) 'Failed public setup was reported successful.'
    Assert-True ($AccessMode -ceq 'lan' -and $PublicURL -ceq 'https://192.168.50.7:9443' -and !$ActiveBackend.HasExited) 'Healthy LAN service was discarded.'
    function Start-QuickTunnel {
        $script:tunnelLaunches++
        $script:TunnelProcess=[pscustomobject]@{url="https://fresh-fixture-$script:tunnelLaunches.trycloudflare.com";HasExited=$false}
        return $script:TunnelProcess
    }
    $script:rejectPublicPage=$true;$script:publishedBeforeVerification=$false
    Assert-True (!(Try-EnableQuick) -and !$script:publishedBeforeVerification -and $AccessMode -ceq 'lan' -and !$VerifiedQuickQROrigin) 'Failed public webpage check enabled a terminal QR, published a descriptor or discarded the LAN service.'
    $script:rejectPublicPage=$false
    $script:timeoutCount=2
    $script:timeoutActions=[Collections.Generic.Queue[string]]::new()
    $script:timeoutActions.Enqueue('wait')
    $script:timeoutActions.Enqueue('retry')
    function Select-QuickTimeoutAction { return $script:timeoutActions.Dequeue() }
    $script:probedOrigins.Clear()
    $script:stoppedTunnels.Clear()
    $published=@(Try-EnableQuick 6>&1)
    Assert-True ($published[-1] -eq $true -and ($published -join ' ').Contains('「导入部署地址」')) 'Explicit successful retry did not publish the phone import guidance.'
    $first='https://fresh-fixture-3.trycloudflare.com';$second='https://fresh-fixture-4.trycloudflare.com'
    Assert-True (($script:probedOrigins -join ',') -ceq "$first,$first,$second" -and
        ($script:stoppedTunnels -join ',') -ceq $first) 'Continue restarted or retry failed to stop the previous owned tunnel.'
    Assert-True ($BackendEnvironment.JOBS_IM_PUBLIC_URL -ceq $second) 'BFF origin did not follow its real public URL.'
    $public=Get-Content -LiteralPath (Join-Path $State 'connection.json') -Raw|ConvertFrom-Json
    Assert-True ($public.tlsTrust -ceq 'system' -and $public.url -ceq $PublicURL -and $VerifiedQuickQROrigin -ceq $second -and !$VerifiedLanQROrigin) 'Public descriptor or QR used a stale URL or private-origin trust.'
    $script:TunnelProcess=[pscustomobject]@{url=$second;HasExited=$true}
    $recovered=@(Recover-TunnelToLocal 'explicit late-exit fixture' 6>&1)
    $recoveredText=$recovered -join ' '
    Assert-True ($recoveredText.Contains((Join-Path $State 'connection.json')) -and $recoveredText.Contains('「导入部署地址」')) 'LAN recovery lost the descriptor path or phone import.'
    $local=Get-Content -LiteralPath (Join-Path $State 'connection.json') -Raw|ConvertFrom-Json
    Assert-True ($AccessMode -ceq 'lan' -and $local.caSha256 -ceq 'fixture-origin-ca' -and !$ActiveBackend.HasExited -and !$VerifiedQuickQROrigin -and $VerifiedLanQROrigin -ceq $PublicURL -and $strictChecks -ge 3 -and $qrRetired -ge 3) 'Late failure did not retire public access and retain strict local service.'
    Assert-True ((Get-Content -LiteralPath (Join-Path $State 'Application/message.txt') -Raw) -ceq 'fixture-message') 'Origin switching changed message data.'
    Remove-LanHandoff
}
Test-Case 'a stop request fences a late restart only for its exact host PID and start time' {
    New-FixtureState 'late-stop-fence';$script:RunId='current-explicit-run'
    Write-PrivateJson (Join-Path $State 'stop-request.json') @{pid=$PID;started=(Get-Process -Id $PID).StartTime.ToUniversalTime().Ticks.ToString();runId=$RunId;nonce='fixture'}
    Assert-Rejected {Assert-NoHostStop}
    Write-PrivateJson (Join-Path $State 'stop-request.json') @{pid=$PID;started='0';runId=$RunId;nonce='different-host-fixture'}
    Assert-NoHostStop
    Write-PrivateJson (Join-Path $State 'stop-request.json') @{pid=$PID;started=(Get-Process -Id $PID).StartTime.ToUniversalTime().Ticks.ToString();runId='previous-run-in-the-same-pwsh-host';nonce='old-run-fixture'}
    Assert-NoHostStop
}
Test-Case 'disk reserve accepts only actual additional bytes above four GiB and rejects negative or overflowing budgets' {
    New-FixtureState 'actual-byte-budget';$script:fakeFree=4L*1024*1024*1024+20L
    function Get-FreeDiskBytes([string]$Path){return $script:fakeFree}
    Assert-DiskBudget $State 20
    Assert-Rejected {Assert-DiskBudget $State 21}
    Assert-Rejected {Assert-DiskBudget $State -1}
    Assert-Rejected {Assert-DiskBudget $State ([long]::MaxValue)}
    $script:fakeFree=4L*1024*1024*1024-1L
    Assert-Rejected {Assert-DiskBudget $State 0}
    $script:fakeFree=256172974080L
    $report=@(Assert-DiskBudget $State -Report 6>&1)
    Assert-True ($report.Count -eq 1 -and [string]$report[0] -ceq '磁盘门禁｜实际可用 256.17 GB｜保留 4.29 GB｜本步预算 0.00 GB') 'Disk report did not display decimal GB.'
}
Test-Case 'Windows tool table retains complete path components, preserves full paths and omits fzf' {
    $script:Resolver='fixture-resolver'
    $versions=[Collections.Generic.List[object]]::new()
    $goPath='C:\Program Files\JobsIM Toolchains\编译工具\go.exe'
    $fzfPath='C:\Program Files\JobsIM Toolchains\fzf.exe'
    $nodePath='C:\Node\node.exe'
    $natsPath='\\sharefs\JobsIM Projects\运营环境目录/server tools/nats.exe'
    $cloudflaredPath='C:\Tools\cloudflared-executable-with-very-long-name.exe'
    function Get-RequiredToolVersion { return [version]'1.27.0' }
    function Invoke-Capture([string]$Executable,[string[]]$Arguments,[int]$Timeout) {
        if ($Arguments[1] -eq 'go') { return @{code=0;text='fixture-go'} }
        return @{code=0;text='fixture-fzf'}
    }
    function Convert-AssetRow([string]$Line,[string]$ToolName) {
        return @{version=@{go='1.27.4';fzf='0.75.0';node='22.10.0';'nats-server'='2.12.3';cloudflared='2026.12.0'}[$ToolName]}
    }
    function Test-ToolCandidate([string]$Path,[string]$ToolName,[string]$Target,[ref]$DetectedVersion) {
        if ($ToolName -eq 'go') {
            $DetectedVersion.Value='1.27.4'
            return $true
        }
        if ($ToolName -eq 'node') {
            $DetectedVersion.Value='22.10.0'
            return $true
        }
        if ($ToolName -in @('nats-server', 'cloudflared')) {
            $DetectedVersion.Value=$Target
            return $true
        }
        if ($Path -eq $fzfPath) {
            $DetectedVersion.Value='0.75.0'
            return $true
        }
        $DetectedVersion.Value='0.74.0'
        return $false
    }
    function Install-VerifiedTool($Asset,[switch]$SingleAttempt) { return $fzfPath }
    function Test-JobsEnterChoiceColor { return $false }
    Assert-True ((Resolve-LatestTool 'go' $goPath -VersionRows $versions) -ceq $goPath) 'A healthy Go tool was not reused.'
    Assert-True ((Resolve-LatestTool 'fzf' 'C:\old\fzf.exe' -VersionRows $versions) -ceq $fzfPath) 'The replacement fzf path was lost.'
    Assert-True ((Resolve-LatestTool 'node' $nodePath -VersionRows $versions) -ceq $nodePath) 'A healthy Node tool was not reused.'
    Assert-True ((Resolve-LatestTool 'nats-server' $natsPath -VersionRows $versions) -ceq $natsPath) 'The UNC path was lost.'
    Assert-True ((Resolve-LatestTool 'cloudflared' $cloudflaredPath -VersionRows $versions) -ceq $cloudflaredPath) 'A long executable name was lost.'
    $output=@(Write-ToolVersionTable $versions 6>&1)
    $table=[string]$output[0]
    $lines=$table -split '\r?\n'
    Assert-True ($output.Count -eq 1 -and $lines.Count -eq 11 -and $lines[0] -match '^┌.*┐$' -and $lines[7] -match '^└.*┘$') 'Tool report did not produce one compact table followed by its full path details.'
    Assert-True ($lines[1] -match '^│ 工具\s+│ 当前版本\s+│ 官方稳定目标\s+│ 采用版本\s+│ 可执行文件') 'Tool report headings are missing.'
    Assert-True ($lines[3] -match 'go\s+│ 1\.27\.4\s+│ 1\.27\.4\s+│ 1\.27\.4\s+│' -and $lines[8] -ceq "可执行文件｜go｜$goPath") 'Go versions or full path are missing.'
    Assert-True ($lines[4].Contains($nodePath) -and !$table.Contains('fzf')) 'The Node path or fzf exclusion is incorrect.'
    Assert-True ($lines[3].Split('│')[5].Trim() -ceq '…\编译工具\go.exe') 'The Go preview split or omitted a directory.'
    Assert-True ($lines[5].Split('│')[5].Trim() -ceq '…/server tools/nats.exe' -and $lines[9] -ceq "可执行文件｜nats-server｜$natsPath") 'The UNC preview changed separators or split a component.'
    Assert-True ($lines[6].Split('│')[5].Trim() -ceq '…' -and $lines[10] -ceq "可执行文件｜cloudflared｜$cloudflaredPath") 'A filename wider than the path column should use the full-path detail alone.'
    $width=$Host.UI.RawUI.LengthInBufferCells($lines[0])
    foreach ($line in $lines[1..7]) {
        Assert-True ($Host.UI.RawUI.LengthInBufferCells($line) -eq $width) 'A border line did not align with the table.'
    }
    Assert-True (!$table.Contains([string][char]27)) 'Plain tool report emitted ANSI.'
}
Test-Case 'Windows CLI uses a new CMD console and keeps per-window builds off the deployment console' {
    $local=[JobsIMOwnedConsole]::CliArguments($true,$true)
    $public=[JobsIMOwnedConsole]::CliArguments($false,$true)
    $fallback=[JobsIMOwnedConsole]::CliArguments($false,$false)
    Assert-True ($local.StartsWith(' /d /v:off /s /c "') -and $local.Contains('"%JOBS_IM_CLI_GO%" -C "%JOBS_IM_CLI_SOURCE%" run -mod=readonly -buildvcs=false ./cmd/jobsim')) 'CLI must use a non-shared executable and quoted child-only paths.'
    Assert-True ($local.Contains('--server "%JOBS_IM_CLI_SERVER%" --ca "%JOBS_IM_CLI_CA%" --fzf "%JOBS_IM_CLI_FZF%" interactive') -and $local.Contains('|| (pause & exit /b 1)')) 'CMD lost local trust, menu arguments or closes before errors can be read.'
    Assert-True ($public -ceq $local.Replace(' --ca "%JOBS_IM_CLI_CA%"','')) 'Public origins should use system trust.'
    Assert-True ($fallback -ceq $public.Replace(' --fzf "%JOBS_IM_CLI_FZF%"','')) 'An absent selector should not leave an empty --fzf argument.'
    $bridge=(Get-Item Function:\Initialize-OwnedConsole).Definition
    Assert-True ($bridge.Contains('CREATE_NEW_CONSOLE=0x00000010') -and $bridge.Contains('Environment.SystemDirectory,"cmd.exe"') -and $bridge.Contains('overrides,CREATE_NEW_CONSOLE).Dispose()')) 'The CLI must have an independent Windows console.'
}
Test-Case 'Windows menu launches independent CLI sessions without taking over the terminal or stopping the service' {
    $Repo=Join-Path $fixture '中文 & ! (100% %PATH%)'
    $State=Join-Path $Repo '临时实例'
    $Go=Join-Path $Repo 'Go 1.27/bin/go.exe'
    [void][IO.Directory]::CreateDirectory($Repo)
    $script:FzfExecutable=Join-Path $Repo '菜单 fzf.exe'
    [IO.File]::WriteAllText($script:FzfExecutable,'fixture')
    $Mode='local';$AccessMode='lan';$script:PublicURL='https://192.168.50.77:9443'
    $script:QrPage='';$script:TunnelProcess=$null
    $windows=[Collections.Generic.List[hashtable]]::new()
    $choices=[Collections.Generic.Queue[string]]::new([string[]]@('cli','cli','stop'))
    function Test-InteractiveDeploymentConsole { return $true }
    function Test-AccessQRPage { return $false }
    function Select-KeyboardChoice { return $choices.Dequeue() }
    function Assert-DiskBudget {}
    function Start-InstanceCliWindow([hashtable]$Environment) { $windows.Add($Environment) }
    $server=[pscustomobject]@{HasExited=$false}
    $lines=@(Wait-InstanceSession $server *>&1)
    Assert-True (!$lines.Count -and $windows.Count -eq 2 -and !$choices.Count -and !$server.HasExited) 'A CLI selection printed output, blocked the next action or stopped the service.'
    Assert-True ($windows[0].JOBS_IM_CLI_GO -ceq $Go -and $windows[0].JOBS_IM_CLI_SOURCE -ceq (Join-Path $Repo '代码/项目代码/项目代码/CLI')) 'CLI path data was altered.'
    Assert-True ($windows[0].JOBS_IM_CLI_FZF -ceq $script:FzfExecutable) 'The selected fzf was not passed as one literal path.'
    Assert-True ($windows[0].JOBS_IM_CLI_SERVER -ceq $script:PublicURL -and $windows[0].JOBS_IM_CLI_CA -ceq (Join-Path $State 'TLS/ca.crt')) 'LAN handoff lost the selected address or public CA.'
    $AccessMode='quick';$script:PublicURL='https://fixture.trycloudflare.com'
    Open-InstanceCLI
    $Mode='server';$AccessMode='production';$script:PublicURL='https://im.example.test'
    $script:FzfExecutable=''
    Open-InstanceCLI
    Assert-True (!$windows[3].ContainsKey('JOBS_IM_CLI_FZF')) 'A missing fzf must not override CLI discovery.'
    Assert-True ($windows[2].JOBS_IM_CLI_SERVER -ceq 'https://fixture.trycloudflare.com' -and !$windows[2].ContainsKey('JOBS_IM_CLI_CA') -and !$windows[3].ContainsKey('JOBS_IM_CLI_CA')) 'Quick or production inherited the private CA.'
    $script:PublicURL='https://invalid.example.test/" & echo unexpected & "'
    $invalid=@(Open-InstanceCLI *>&1)
    Assert-True ($invalid.Count -eq 1 -and $windows.Count -eq 4 -and !$invalid[0].ToString().Contains('unexpected')) 'An invalid server value escaped its CMD argument or was echoed to the parent.'
    $script:PublicURL='https://im.example.test'
    function Start-InstanceCliWindow { throw 'raw launch failure' }
    $failure=@(Open-InstanceCLI *>&1)
    Assert-True ($failure.Count -eq 1 -and $failure[0].ToString().Contains('cmd.exe') -and !$failure[0].ToString().Contains('raw launch failure') -and !$server.HasExited) 'Failed CMD launch leaked details or attempted inline login.'
}
Test-Case 'Windows internal loopback skips encoder and QR menu even if a stale page path exists' {
    New-FixtureState 'loopback-without-qr'
    $script:Mode='local';$script:AccessMode='loopback';$script:PublicURL='https://127.0.0.1:9443'
    $script:QrBinary='';$script:QrPage='fixture-old-page';$script:TunnelProcess=$null
    function Invoke-Tool { throw 'Loopback unexpectedly called an external tool.' }
    function Test-InteractiveDeploymentConsole { return $true }
    function Select-KeyboardChoice([string[]]$Items,[string]$Header,[switch]$KeyboardOnly,[switch]$AllowBack) {
        if ($AllowBack) {
            Assert-True ($Items[0].StartsWith('stop|') -and $Header.Contains('左方向键')) 'Miscellaneous actions do not offer left-arrow return.'
            return 'stop'
        }
        Assert-True ($KeyboardOnly -and ($Items -join ',') -ceq 'result|返回部署结果,website|项目官网,admin|后端管理,public|浏览器 Web 用户端,cli|CLI 终端 / 命令行用户端,other|其他') 'Result menu order or keyboard navigation is incorrect.'
        return 'other'
    }
    New-AccessQR
    Wait-InstanceSession ([pscustomobject]@{HasExited=$false})
    Assert-True (!$QrBinary -and !(Test-Path -LiteralPath (Join-Path $State 'AccessQR'))) 'Loopback staged a QR binary or page.'
    $script:AccessMode='quick';$script:PublicURL='https://fixture.trycloudflare.com'
    Assert-True (Test-AccessQR) 'Valid Quick origin lost its QR eligibility.'
}
Test-Case 'Windows QR page opens only on request and expires old PNG and SVG after changing address' {
    New-FixtureState 'browser-qr'
    $script:Mode='local';$script:AccessMode='lan';$script:PublicURL='https://192.168.50.77:9443'
    $script:QrBinary='';$script:QrPage='';$script:TunnelProcess=$null;$script:Go='fixture-go'
    $invocations=[Collections.Generic.List[object]]::new()
    $viewerCalls=[Collections.Generic.List[string]]::new()
    function Invoke-Tool([string]$Exe,[string[]]$Arguments,[hashtable]$Environment,[switch]$CaptureUtf8) {
        $invocations.Add([pscustomobject]@{Exe=$Exe;Arguments=$Arguments;Capture=$CaptureUtf8.IsPresent})
        if ($Arguments[0] -eq '--expire') {
            [IO.File]::WriteAllText((Join-Path $Arguments[2] 'index.html'),'fixture expired')
            return
        }
        if ($CaptureUtf8) {
            foreach ($name in @('index.html','01.png','01.svg','02.png','02.svg','03.png','03.svg','unknown')) {
                [IO.File]::WriteAllText((Join-Path $Arguments[1] $name),'fixture page')
            }
            return "fixture output that should stay out of the summary"
        }
        $binary=$Arguments[[Array]::IndexOf($Arguments,'-o')+1]
        [IO.Directory]::CreateDirectory((Split-Path $binary -Parent)) | Out-Null
        [IO.File]::WriteAllText($binary,'fixture encoder')
    }
    function Start-Process([string]$FilePath) { $viewerCalls.Add($FilePath) }
    $firstOrigin=$PublicURL
    $renderOutput=New-AccessQR
    New-AccessQR
    $firstPage=$QrPage
    Assert-True (!$renderOutput -and $viewerCalls.Count -eq 0 -and (Test-AccessQRPage)) 'Generation printed private output, launched a viewer or failed to publish the QR page.'
    if ([Environment]::UserInteractive) {
        Open-AccessQRPage
        Assert-True ($viewerCalls.Count -eq 1 -and $viewerCalls[0] -ceq $firstPage) 'Menu could not open the current offline page.'
    }
    Expire-AccessQR
    $oldFolder=Split-Path $firstPage -Parent
    Assert-True (!$QrPage -and [IO.File]::ReadAllText($firstPage) -ceq 'fixture expired' -and
        !(Test-Path -LiteralPath (Join-Path $oldFolder '01.png')) -and
        !(Test-Path -LiteralPath (Join-Path $oldFolder '03.svg')) -and
        (Test-Path -LiteralPath (Join-Path $oldFolder 'unknown'))) 'Old path or images remained active, or an unknown file was removed.'
    $script:PublicURL='https://fixture.trycloudflare.com'
    New-AccessQR
    Assert-True ($firstPage -cne $QrPage -and (Test-AccessQRPage) -and [IO.File]::ReadAllText($firstPage) -ceq 'fixture expired') 'A new address reused its retired page path.'
    Assert-True ($invocations.Count -eq 4 -and $invocations[0].Arguments -contains 'build') 'The encoder was rebuilt or a page rendered more than once per address.'
    $generation=0
    foreach ($invocation in @($invocations[1],$invocations[3])) {
        $origin=@($firstOrigin,$PublicURL)[$generation]
        $generation++
        $entries=$invocation.Arguments | Where-Object { $_ -match '^(项目官网|后端管理|用户端)\|' }
        Assert-True ($invocation.Capture -and $invocation.Arguments -contains '--matrix-only' -and
            !($invocation.Arguments -like '--terminal-*') -and ($entries -join ',') -ceq "项目官网|$origin/website/,后端管理|$origin/admin/,用户端|$origin/") 'Offline images requested terminal output or used a different URL.'
    }
}
Test-Case 'Windows verified Quick and LAN summaries render the exact URL beneath each title and retain fallback' {
    New-FixtureState 'inline-quick-qr'
    $script:QrBinary='fixture-encoder';$script:QrPage='';$script:Mode='local';$script:AccessMode='quick'
    $script:PublicURL='https://fresh-quick.trycloudflare.com';$script:VerifiedQuickQROrigin=$PublicURL
    $calls=[Collections.Generic.List[string]]::new()
    $size=[Management.Automation.Host.Size]::new(120,60)
    function New-AccessQR { $calls.Add('offline') }
    function Write-AccessQRPath { $calls.Add('offline-path-if-ready') }
    function Write-JobsEnterChoiceText([string]$Text) {}
    function Write-DeploymentUrls([string]$Text,[string]$Style) { $calls.Add("url:$Text") }
    function Get-DeploymentAdmin { return @{status='ready'} }
    function Write-PrivateDeploymentConsoleText { $calls.Add('credential-leak') }
    function Get-AccessQRWindow { return $size }
    function Test-InteractiveDeploymentConsole { return $false }
    function Invoke-Capture([string]$Exe,[string[]]$Arguments,[int]$Seconds,[switch]$CaptureUtf8) {
        if ($Exe -cne $QrBinary -or !$CaptureUtf8 -or $Seconds -ne 5 -or $Arguments.Count -ne 7 -or
            $Arguments[0] -cne '--terminal-entry' -or ($Arguments[2..6] -join ' ') -cne '--terminal-width 120 --terminal-height 60 --ansi') {
            $calls.Add('unexpected encoder call')
        }
        $calls.Add("qr:$($Arguments[1])")
        return [pscustomobject]@{code=2;text='suppressed encoder error'}
    }
    foreach ($access in 'quick','lan') {
        if ($access -eq 'lan') {
            $script:AccessMode='lan';$script:BindAddress='192.168.50.77';$script:PublicURL="https://${BindAddress}:$HttpsPort"
            $script:VerifiedQuickQROrigin='';$script:VerifiedLanQROrigin=$PublicURL
        }
        $calls.Clear()
        $output=@(Write-AccessSummaryCards 6>&1)
        $expected=@('offline') + @(foreach ($path in '/website/','/admin/','/') { "url:$PublicURL$path"; "qr:$PublicURL$path" }) +
            @("url:JobsIMKits 官网：$PublicURL/website/JobsIMKits/","url:JobsMobileDB 官网：$PublicURL/website/JobsMobileDB/",'offline-path-if-ready')
        Assert-True (($calls -join ',') -ceq ($expected -join ',') -and
            $output.Count -eq 3 -and ($output -join ' ') -notmatch 'suppressed encoder error') 'Terminal QR was out of order, leaked encoder/administrator data, or omitted the fallback.'
    }
    foreach ($scenario in 'unverified','stale','suffix-spoof','no-vt','lan-unverified','lan-stale','lan-loopback','production') {
        $size=[Management.Automation.Host.Size]::new(120,60)
        $script:Mode='local';$script:AccessMode='quick';$script:PublicURL='https://fresh-quick.trycloudflare.com';$script:VerifiedQuickQROrigin=$PublicURL
        $script:VerifiedLanQROrigin=''
        switch ($scenario) {
            'unverified' { $script:VerifiedQuickQROrigin='' }
            'stale' { $script:PublicURL='https://address-changed.trycloudflare.com' }
            'suffix-spoof' { $script:PublicURL='https://fresh-quick.trycloudflare.com.example';$script:VerifiedQuickQROrigin=$PublicURL }
            'no-vt' { $size=$null }
            'lan-unverified' { $script:AccessMode='lan';$script:PublicURL="https://${BindAddress}:$HttpsPort" }
            'lan-stale' { $script:AccessMode='lan';$script:PublicURL="https://${BindAddress}:$HttpsPort";$script:VerifiedLanQROrigin='https://192.168.50.70:9443' }
            'lan-loopback' { $script:AccessMode='lan';$script:BindAddress='127.0.0.1';$script:PublicURL="https://${BindAddress}:$HttpsPort";$script:VerifiedLanQROrigin=$PublicURL }
            'production' { $script:Mode='server' }
        }
        $calls.Clear()
        Write-AccessQR "$PublicURL/website/"
        Assert-True ($calls.Count -eq 0) "Terminal encoder ran for $scenario."
    }
    $script:Mode='local';$script:AccessMode='loopback';$script:PublicURL='https://127.0.0.1:9443'
    $script:VerifiedQuickQROrigin='';$script:VerifiedLanQROrigin='';$script:QrBinary=''
}
Test-Case 'Windows LAN chooses and logs an explicit Wi-Fi IP before offering separately confirmed Quick' {
    New-FixtureState 'lan-guidance'
    $script:RunId='lan-guidance-fixture'
    $script:Mode='local';$script:PublicURL='https://127.0.0.1:9443';$script:BindAddress='127.0.0.1';$script:AccessMode='loopback'
    $script:CaFingerprint='FIXTURE-ONLY';$script:QrPage='';$script:TunnelProcess=$null
    [IO.Directory]::CreateDirectory((Join-Path $State 'Logs'))|Out-Null
    function Get-WifiPrivateIPv4 { return '192.168.50.77' }
    function Select-KeyboardChoice([string[]]$Items,[string]$Header,[switch]$AllowBack) {
        if ($Items[0].StartsWith('192.168.50.77|')) { return '192.168.50.77' }
        return 'quick'
    }
    $selection = Select-LocalAccess
    Assert-True ($selection -eq 'delivery' -and $QuickRequested -and $AccessMode -eq 'lan' -and $BindAddress -eq '192.168.50.77' -and $PublicURL -eq 'https://192.168.50.77:9443' -and (Test-AccessQR)) 'The optional domain replaced LAN before explicit public confirmation.'
    $display=[Collections.Generic.List[string]]::new()
    function Write-DeploymentUrls([string]$Text,[string]$Style) {
        Assert-True ($Style -ceq '1') 'Phone URL was not emphasized.'
        $display.Add($Text)
    }
    Write-PhoneSetup -DownloadReady
    $log=Get-Content -LiteralPath (Join-Path $State 'Logs/phone-setup.log') -Raw
    Assert-True ($log.Contains($PublicURL) -and $log.Contains((Join-Path $State 'TLS/ca.crt')) -and $log.Contains((Get-LanHandoffFile)) -and $log.Contains('「导入部署地址」') -and $log.Contains($CaFingerprint) -and !$log.Contains([char]27)) 'Phone setup failed to preserve plain actual URL and CA identity.'
    Assert-True (($display -join ',') -ceq "$PublicURL,$PublicURL/api/deployment/connection.json,$PublicURL/api/deployment/ca.crt") 'Phone setup must present each usable URL once.'
    function Select-KeyboardChoice([string[]]$Items,[string]$Header,[switch]$AllowBack) {
        Assert-True ($AllowBack -and $Items.Count -eq 2) 'Access choices lost back navigation or acquired a third option.'
        return 'cancel'
    }
    Assert-Rejected { Select-LocalAccess 'delivery' }
    Assert-True (!$QuickRequested) 'Escape retained the previous Quick choice.'
    function Get-WifiPrivateIPv4 { return }
    Assert-Rejected { Select-LocalAccess }
}
Test-Case 'Windows LAN publishes one fresh handoff and probes both strict HTTPS files before advertising' {
    New-FixtureState 'lan-file-handoff'
    $script:Mode='local';$script:AccessMode='lan';$script:BindAddress='192.168.50.77';$script:PublicURL='https://192.168.50.77:9443'
    $script:ExpectedDeploymentId='fixture-deployment';$script:CaFingerprint='FIXTURE-ONLY'
    $script:HealthResolve=@();$script:Curl='fixture curl';$script:RunId=[Guid]::NewGuid().ToString('N')
    $script:HandoffProbes=[Collections.Generic.List[string]]::new();$script:HandoffAvailable=$true
    foreach ($folder in 'Bin','Tools','Logs') { [IO.Directory]::CreateDirectory((Join-Path $State $folder))|Out-Null }
    [IO.File]::WriteAllText((Join-Path $State 'Bin/JobsIMd.exe'),'fixture; never executed')
    $descriptor=Join-Path $State 'connection.json'
    [IO.File]::WriteAllText($descriptor,'{"url":"https://stale.example"}')
    Write-PrivateJson (Join-Path $State 'bootstrap.json') @{deploymentId=$ExpectedDeploymentId;protocolVersion='1'}
    function Start-ConsoleProcess([string]$Executable,[string[]]$Arguments,[string]$Directory,[hashtable]$Environment) {
        $script:HandoffLaunchEnvironment=$Environment
        return (Get-Process -Id $PID)
    }
    function New-AccessQR {}
    function Expire-AccessQR {}
    function Invoke-Capture([string]$Exe,[string[]]$Arguments,[int]$Seconds=30) {
        $script:HandoffProbes.Add($Arguments[-1])
        Assert-True ($Exe -eq $Curl -and $Seconds -eq 6 -and $Arguments -contains '--cacert' -and
            $Arguments -contains (Join-Path $State 'TLS/ca.crt') -and $Arguments -notcontains '--insecure') 'LAN handoff probe did not retain strict CA verification.'
        $ready = Get-Content -LiteralPath (Get-LanHandoffFile) -Raw | ConvertFrom-Json
        Assert-True ($ready.url -ceq 'https://192.168.50.77:9443' -and $ready.caSha256 -ceq $CaFingerprint) 'Gateway was probed before the current LAN descriptor was published.'
        return [pscustomobject]@{code=$(if($script:HandoffAvailable){0}else{22});text='fixture HTTP response'}
    }
    $caller=@{JOBS_IM_LAN_CONNECTION_FILE='/untrusted/caller-override';JOBS_IM_PUBLIC_URL=$PublicURL}
    $process=Start-BackendProcess @('--fixture') $caller
    $process.Dispose()
    $handoff=Get-LanHandoffFile
    Assert-True ([IO.Path]::IsPathFullyQualified($handoff) -and $script:HandoffLaunchEnvironment.JOBS_IM_LAN_CONNECTION_FILE -ceq $handoff -and
        $caller.JOBS_IM_LAN_CONNECTION_FILE -ceq '/untrusted/caller-override' -and !(Test-Path -LiteralPath $handoff)) 'LAN gateway inherited or exposed a stale descriptor at startup.'
    $out=Publish-CurrentConnection -SkipQR 6>&1
    $log=Get-Content -LiteralPath (Join-Path $State 'Logs/phone-setup.log') -Raw
    Assert-True (($script:HandoffProbes -join ',') -ceq "$PublicURL/api/deployment/connection.json,$PublicURL/api/deployment/ca.crt" -and
        $log.Contains("$PublicURL/api/deployment/connection.json") -and $log.Contains("$PublicURL/api/deployment/ca.crt") -and
        $log.Contains($handoff) -and $log.Contains((Join-Path $State 'TLS/ca.crt')) -and !$log.Contains([char]27)) 'Verified download or direct transfer guidance was incomplete.'
    Assert-True ((Get-Content -LiteralPath $handoff -Raw|ConvertFrom-Json).url -ceq $PublicURL) 'The download retained a stale address.'
    $script:AccessMode='quick';$script:PublicURL='https://fixture.trycloudflare.com'
    $process=Start-BackendProcess @('--fixture') $caller
    $process.Dispose()
    $script:HandoffProbes.Clear()
    Publish-CurrentConnection -SkipQR
    $publicReceipt = Get-Content -LiteralPath $descriptor -Raw | ConvertFrom-Json
    Assert-True ($script:HandoffLaunchEnvironment.JOBS_IM_LAN_CONNECTION_FILE -ceq $handoff -and
        $publicReceipt.url -ceq $PublicURL -and $publicReceipt.tlsTrust -ceq 'system' -and
        ($script:HandoffProbes -join ',') -ceq 'https://192.168.50.77:9443/api/deployment/connection.json,https://192.168.50.77:9443/api/deployment/ca.crt') 'The tunnel replaced the local phone receipt or published it through the public URL.'
    Remove-LanHandoff
    Assert-True (!(Test-Path -LiteralPath (Split-Path $handoff -Parent)) -and (Test-Path -LiteralPath $descriptor)) 'Session cleanup touched persistent state or left the live handoff file.'
    $script:RunId=[Guid]::NewGuid().ToString('N');$script:HandoffAvailable=$false
    $script:AccessMode='lan';$script:PublicURL='https://192.168.50.77:9443'
    $process=Start-BackendProcess @('--fixture') $caller
    $process.Dispose()
    $fallback=(Publish-CurrentConnection -SkipQR 6>&1) -join ' '
    Assert-True ($fallback.Contains('本轮 HTTPS 文件下载未就绪') -and $fallback.Contains((Get-LanHandoffFile)) -and
        $fallback.Contains((Join-Path $State 'TLS/ca.crt')) -and !$fallback.Contains('/api/deployment/')) 'An unready download did not leave direct two-file transfer available.'
    Remove-LanHandoff
    foreach ($route in 'loopback','server') {
        $script:Mode=if($route -eq 'server'){'server'}else{'local'}
        $script:AccessMode=$route
        $process=Start-BackendProcess @('--fixture') $caller
        $process.Dispose()
        Assert-True (!$script:HandoffLaunchEnvironment.ContainsKey('JOBS_IM_LAN_CONNECTION_FILE')) 'A non-LAN launch received a file download override.'
    }
}
Test-Case 'Windows certificate sharing requires explicit runtime consent and clears only its own state' {
    New-FixtureState 'runtime-ca-share'
    $script:Mode='local';$script:AccessMode='lan'
    $script:RunId=[Guid]::NewGuid().ToString('N')
    $receipt=Get-LanHandoffFile
    $script:LanHandoffDirectory=Split-Path $receipt -Parent
    [IO.Directory]::CreateDirectory($script:LanHandoffDirectory)|Out-Null
    [IO.File]::WriteAllText($receipt,'fixture LAN receipt')
    $request=Join-Path $script:LanHandoffDirectory 'phone-ca-ngrok-request'
    $result=Join-Path $script:LanHandoffDirectory 'phone-ca-ngrok-url'
    $script:NgrokCaRequested=$false
    $script:caShareChoice='cancel';$script:caShareReports=0
    function Test-NgrokCaShareAvailable { return $true }
    function Show-NgrokCaShare { $script:caShareReports++ }
    function Select-KeyboardChoice([string[]]$Items,[string]$Header) { return $script:caShareChoice }
    Request-NgrokCaShare
    Assert-True (!(Test-Path -LiteralPath $request) -and !$script:NgrokCaRequested -and $script:caShareReports -eq 0) 'Cancelling CA sharing wrote runtime consent.'
    $script:caShareChoice='publish'
    $script:AccessMode='quick'
    Request-NgrokCaShare
    Assert-True (!(Test-Path -LiteralPath $request)) 'Quick allowed sharing the LAN-only CA.'
    $script:AccessMode='lan'
    Request-NgrokCaShare
    Assert-True ([Convert]::ToHexString([IO.File]::ReadAllBytes($request)) -ceq '73686172652D63612D76310A' -and $script:caShareReports -eq 1) 'Explicitly approved CA sharing wrote the wrong request bytes.'
    Request-NgrokCaShare
    Assert-True ($script:caShareReports -eq 2) 'The existing share was not re-displayed.'
    [IO.File]::WriteAllText($result,'fixture CA-only URL')
    Clear-NgrokCaShareFiles
    Assert-True (!(Test-Path -LiteralPath $request) -and !(Test-Path -LiteralPath $result) -and !$script:NgrokCaRequested -and (Test-Path -LiteralPath $receipt)) 'Retiring CA sharing changed the LAN descriptor or left stale consent.'
    Remove-LanHandoff
}
Test-Case 'Windows LAN issues a strict SAN certificate and leaves original TLS unchanged' {
    # Force the full first-signing CA path past OpenSSL's automatic serial filename limit.
    New-FixtureState ('lan-certificate-' + ('x' * 120))
    $script:Mode='local';$script:AccessMode='loopback';$script:BindAddress='127.0.0.1';$script:LanTLSDirectory=''
    function Get-FreeDiskBytes([string]$Path){ return 8L*1024*1024*1024 }
    $script:OpenSSL=if($env:JOBS_IM_OPENSSL){$env:JOBS_IM_OPENSSL}else{(Get-Command openssl -CommandType Application|Select-Object -First 1).Source}
    $tls=Join-Path $State 'TLS'
    [IO.Directory]::CreateDirectory($tls)|Out-Null
    Prepare-TLS
    Assert-True (!(Test-Path -LiteralPath (Join-Path $tls 'ca.srl'))) 'Initial signing relied on a CA serial sidecar.'
    $proof=@(Get-ChildItem -LiteralPath $tls -File | Sort-Object Name | Get-FileHash | ForEach-Object Hash)
    $script:AccessMode='lan';$script:BindAddress='192.168.50.77'
    $leaf=Resolve-BackendCertificate
    Assert-True ($leaf -ceq (Join-Path $LanTLSDirectory 'server.crt')) 'LAN leaf overwrote original TLS.'
    Invoke-Tool $OpenSSL @('verify','-x509_strict','-purpose','sslserver','-verify_ip',$BindAddress,'-CAfile',(Join-Path $tls 'ca.crt'),$leaf)
    Remove-SessionCertificate
    $after=@(Get-ChildItem -LiteralPath $tls -File | Sort-Object Name | Get-FileHash | ForEach-Object Hash)
    Assert-True (($proof -join ',') -ceq ($after -join ',') -and !(Test-Path -LiteralPath $leaf)) 'Original TLS changed or session leaf remained.'
}
# Model the ConsoleHost cell contract without writing to the test runner's screen.
function New-FixtureProgressConsole {
    $ui=[pscustomobject]@{
        BufferSize=[Management.Automation.Host.Size]::new(100,20)
        WindowSize=[Management.Automation.Host.Size]::new(100,20)
        CursorPosition=[Management.Automation.Host.Coordinates]::new(0,0)
        Rows=@{}
        Reservations=0
        Updates=0
        Clears=0
    }
    $ui | Add-Member ScriptMethod LengthInBufferCells {
        param([string]$Line)
        return ($Line -replace '[^\x00-\x7f]', 'xx').Length
    }
    $ui | Add-Member ScriptMethod PutLine {
        param([int]$Row,[string]$Line)
        $cells=[Collections.Generic.List[Management.Automation.Host.BufferCell]]::new()
        foreach ($char in $Line.ToCharArray()) {
            $wide=([int]$char -gt 127)
            $kind=if ($wide) {'Leading'} else {'Complete'}
            $cells.Add([Management.Automation.Host.BufferCell]::new($char,'Gray','Black',$kind))
            if ($wide) { $cells.Add([Management.Automation.Host.BufferCell]::new([char]0,'Gray','Black','Trailing')) }
        }
        $this.Rows[$Row]=$cells
    }
    $ui | Add-Member ScriptMethod GetBufferContents {
        param($Area)
        $result=[Management.Automation.Host.BufferCell[,]]::new(1,$Area.Right-$Area.Left+1)
        $row=$this.Rows[$Area.Top]
        for ($index=$Area.Left;$index -le $Area.Right;$index++) {
            $result[0,($index-$Area.Left)]=if ($row -and $row.Count -gt $index) { $row[$index] } else { [Management.Automation.Host.BufferCell]::new(' ','Gray','Black','Complete') }
        }
        return ,$result
    }
    $ui | Add-Member ScriptMethod SetBufferContents {
        param($Location,$Contents)
        if ($Location -is [Management.Automation.Host.Rectangle]) {
            $this.Rows.Remove($Location.Top)
            $this.Clears++
        } else {
            for ($column=0;$column -lt $Contents.GetLength(1);$column++) { $this.Rows[$Location.Y][$Location.X+$column]=$Contents[0,$column] }
            $this.Updates++
        }
    }
    return $ui
}
# Reserve a row and advance the cursor so test logs exercise the original log positions.
function Write-FixtureProgressLine($Console,[string]$Line) {
    $Console.PutLine($Console.CursorPosition.Y,$Line)
    $Console.Reservations++
    $Console.CursorPosition=[Management.Automation.Host.Coordinates]::new(0,($Console.CursorPosition.Y+1))
}
Test-Case 'Windows deployment timer updates only its row and preserves captured compiler output and failures' {
    $console=New-FixtureProgressConsole
    function Write-DeploymentProgressLine([string]$Line) { Write-FixtureProgressLine $console $Line }
    function Assert-DiskBudget([string]$Path,[long]$Additional=0) { }
    Start-DeploymentProgress
    $script:DeploymentProgress.Console=$console
    $transition=Set-DeploymentPhase '编译 Go 后端' 6>&1
    Assert-True (($transition -join '|') -match '^部署阶段｜准备部署工具｜完成，用时 \d{2}:\d{2}:\d{2}\|部署阶段｜编译 Go 后端｜开始$') 'Stage transition did not log both boundaries.'
    Update-DeploymentProgress
    Assert-True (!$console.Reservations) 'A subsecond tick was emitted.'
    try {
        $exe=[Environment]::ProcessPath
        $output=Invoke-Tool $exe @('-NoLogo','-NoProfile','-NonInteractive','-Command','Start-Sleep -Milliseconds 2250; Write-Output "fixture compiler output"') @{} '' $Repo 6>&1
        Assert-True ($console.Reservations -eq 1 -and $console.Updates -ge 1 -and $script:DeploymentProgress.Anchor -match '00:00:0[2-9].*编译 Go 后端') 'Missing consecutive elapsed ticks on a single row.'
        Assert-True ([string]$output -ceq 'fixture compiler output') 'Compiler output changed.'
        $console.PutLine(1,'actual background log')
        $console.CursorPosition=[Management.Automation.Host.Coordinates]::new(0,2)
        $output=Invoke-Capture $exe @('-NoLogo','-NoProfile','-NonInteractive','-Command','Start-Sleep -Seconds 2; Write-Output "failed capture"; exit 23') 10
        Assert-True ($output.code -eq 23 -and $output.text -ceq 'failed capture') 'Capture lost its output or exit code.'
        $output=Invoke-Capture $exe @('-NoLogo','-NoProfile','-NonInteractive','-Command','Start-Sleep -Seconds 10') 1
        Assert-True ($output.code -eq 75 -and $output.text -ceq 'query timed out') 'Capture changed its timeout result.'
        $reported=$null
        try { Invoke-Tool $exe @('-NoLogo','-NoProfile','-NonInteractive','-Command','Start-Sleep -Milliseconds 1150; exit 24') @{} '' $Repo }
        catch { $reported=$_.Exception.Message }
        Assert-True ($reported -match '退出码24') 'Build failure lost the real exit code.'
    } finally { $final=Complete-DeploymentProgress '部署失败' 6>&1 }
    $savedLog=-join $console.Rows[1].Character
    Assert-True ($savedLog -ceq 'actual background log' -and $console.CursorPosition.Y -eq 2 -and $console.Clears -eq 1 -and !$console.Rows.ContainsKey(0)) 'Clearing or redraw changed the log row or cursor.'
    Assert-True ($final.Count -eq 2 -and [string]$final[0] -match '^部署阶段｜编译 Go 后端｜部署失败，用时 \d{2}:\d{2}:\d{2}$' -and [string]$final[1] -match '^部署失败｜总耗时 \d{2}:\d{2}:\d{2}$' -and !$script:DeploymentProgress) 'Final result or timer release failed.'
}
Test-Case 'Windows progress rotates in the same console row even within one elapsed second' {
    $console=New-FixtureProgressConsole
    function Write-DeploymentProgressLine([string]$Line) { Write-FixtureProgressLine $console $Line }
    Start-DeploymentProgress
    $script:DeploymentProgress.Console=$console
    try {
        $frames=foreach ($tick in 1..4) {
            $script:DeploymentProgress.PhaseStart=$script:DeploymentProgress.Clock.Elapsed - [TimeSpan]::FromMilliseconds(210*$tick)
            Update-DeploymentProgress
            $console.Rows[0][-1].Character
        }
        Assert-True (($frames -join '') -ceq '|/-\' -and $console.Reservations -eq 1) 'Missing rotation on one row.'
    } finally { Complete-DeploymentProgress '部署已取消' }
    Assert-True ($console.Clears -eq 1) 'The spinner survived the end of a stage.'
    Assert-True (([regex]::Matches([IO.File]::ReadAllText($source),'关闭此运行终端，服务将结束')).Count -eq 1) 'Repeated session notice.'
}
Test-Case 'Windows ignores a stale or resized progress row and retains all later logs' {
    foreach ($condition in 'log replacement','resize') {
        $console=New-FixtureProgressConsole
        function Write-DeploymentProgressLine([string]$Line) { Write-FixtureProgressLine $console $Line }
        Start-DeploymentProgress
        $script:DeploymentProgress.Console=$console
        $script:DeploymentProgress.PhaseStart=[TimeSpan]::FromSeconds(-1)
        Update-DeploymentProgress
        Assert-True ($console.Reservations -eq 1 -and $script:DeploymentProgress.Console) 'Fixture failed to reserve an anchored progress row.'
        if ($condition -eq 'log replacement') { $console.PutLine(0,'log after console scroll') }
        else { $console.WindowSize=[Management.Automation.Host.Size]::new(80,20) }
        $script:DeploymentProgress.PhaseStart=[TimeSpan]::FromSeconds(-2)
        Update-DeploymentProgress
        Assert-True (!$script:DeploymentProgress.Console -and $console.Updates -eq 0) 'A stale or resized timer row was touched.'
        Complete-DeploymentProgress '部署已取消'
        Assert-True ($console.Reservations -eq 1 -and $console.Clears -eq 0) 'Fallback erased a stale row or drew a replacement.'
    }
}
Test-Case 'Windows HTTPS readiness leaves the same reserved timer row through captured retries' {
    $console=New-FixtureProgressConsole
    function Write-DeploymentProgressLine([string]$Line) { Write-FixtureProgressLine $console $Line }
    $script:ReadinessAttempts=0
    $script:HealthResolve=@()
    $script:Curl='fixtures only'
    function Invoke-Tool([string]$Exe,[string[]]$Arguments,[hashtable]$Environment,[string]$OutputFile) {
        $script:ReadinessAttempts++
        Assert-True ($OutputFile.EndsWith('bootstrap.json') -and $Arguments -contains '--cacert') 'Readiness probe lost its strict captured output.'
        if ($script:ReadinessAttempts -eq 1) { throw 'Synthetic listener startup delay.' }
    }
    Start-DeploymentProgress
    Set-DeploymentPhase '启动服务并验证 HTTPS'
    $script:DeploymentProgress.Console=$console
    $script:DeploymentProgress.PhaseStart=[TimeSpan]::FromSeconds(-2)
    try {
        Wait-BackendReady ([pscustomobject]@{HasExited=$false})
        Assert-True ($script:ReadinessAttempts -eq 2 -and $console.Reservations -eq 1 -and $console.Clears -eq 0) 'Readiness split its progress row across retries.'
    } finally { Complete-DeploymentProgress '部署就绪' }
    Assert-True ($console.Clears -eq 1) 'Readiness left a stale progress row.'
}
Test-Case 'Windows plain output retains stage records without touching the console buffer' {
    function Test-JobsEnterChoiceColor {return $false}
    function Write-DeploymentProgressLine {throw 'Plain output wrote a terminal-only progress frame.'}
    foreach ($condition in 'redirected','unsupported','narrow') {
        $start=Start-DeploymentProgress 6>&1
        Assert-True ([string]$start -ceq '部署阶段｜准备部署工具｜开始') 'Plain output missed the stage start.'
        Assert-True (!$script:DeploymentProgress.Console) 'Redirected host enabled dynamic output.'
        if ($condition -ne 'redirected') {
            $console=New-FixtureProgressConsole
            if ($condition -eq 'unsupported') {
                $console | Add-Member ScriptMethod GetBufferContents {throw 'No screen buffers in this host.'} -Force
            } else { $console.WindowSize=[Management.Automation.Host.Size]::new(20,20) }
            $script:DeploymentProgress.Console=$console
        }
        $script:DeploymentProgress.PhaseStart=[TimeSpan]::FromSeconds(-2)
        try {
            Update-DeploymentProgress
            Assert-True (!$script:DeploymentProgress.Console) 'An unusable screen buffer did not fall back to plain output.'
        } finally {$final=Complete-DeploymentProgress '部署就绪' 6>&1}
        Assert-True ($final.Count -eq 2 -and [string]$final[0] -match '^部署阶段｜准备部署工具｜完成，用时 \d{2}:\d{2}:\d{2}$' -and [string]$final[1] -match '^部署就绪｜总耗时 \d{2}:\d{2}:\d{2}$') 'Plain output missed the stage and round outcomes.'
    }
    Assert-True ((Format-DeploymentElapsed ([TimeSpan]::FromSeconds(90063))) -ceq '25:01:03') 'Elapsed display wrapped after 24 hours.'
}
Test-Case 'Windows no-backup reset requests exact YES until confirmation without reopening fzf' {
    . (Join-Path $Repo '部署/公共组件/数据库数据归零/reset.ps1')
    $Action = 'reset-database'
    $answers = [Collections.Generic.Queue[hashtable]]::new()
    $prompts = [Collections.Generic.List[string]]::new()
    function Clear-JobsConfigPendingInput {}
    function Select-KeyboardChoice { throw 'Incorrect YES opened another fzf menu.' }
    function Test-JobsEnterChoiceColor { return $false }
    function Read-JobsConfigChoice([string]$Prompt, [switch]$AllowBack, [switch]$HideBackHint) {
        Assert-True ($AllowBack -and $HideBackHint -and !$Prompt) 'Retry added redundant text or lost return handling.'
        $prompts.Add($Prompt)
        return $answers.Dequeue()
    }
    foreach ($answer in @('', 'yes', ' YES ', 'YES')) {
        $answers.Enqueue(@{ Back = $false; Answer = $answer })
    }
    $result = @(Confirm-DatabaseResetWithoutBackup 6>&1)
    $warningsShown = @($result | Where-Object { [string]$_ -ceq '⚠️  高危操作  👉  输入大写YES进行二次确认。← 回到上一页配置。' })
    $errorsShown = @($result | Where-Object { [string]$_ -ceq '确认未通过，未执行归零。' })
    Assert-True ($prompts.Count -eq 4 -and $warningsShown.Count -eq 4 -and $errorsShown.Count -eq 3) 'Invalid confirmations did not remain on the prompt.'
    Assert-True ($result[-1].backupRoot -ceq '') 'Exact YES did not authorize the no-backup path.'
    $answers.Enqueue(@{ Back = $true; Answer = $null })
    Assert-True ((Confirm-DatabaseResetWithoutBackup) -ceq 'back') 'Left key did not return to the reset method.'
    $answers.Enqueue(@{ Back = $false; Answer = $null })
    Assert-True ($null -eq (Confirm-DatabaseResetWithoutBackup)) 'Escape did not cancel the standalone operation.'
    $Action = 'run'
    $answers.Enqueue(@{ Back = $false; Answer = $null })
    Assert-Rejected { Confirm-DatabaseResetWithoutBackup }
}
Test-Case 'Windows SQLite reset uses only the default CLI directory and an offline native helper' {
    . (Join-Path $Repo '部署/公共组件/数据库数据归零/reset.ps1')
    New-FixtureState 'CLI 分区 [A]'
    $originalAppData = $env:APPDATA
    $expectedDeployment = '00000000-0000-0000-0000-000000000001'
    $calls = [Collections.Generic.List[string]]::new()
    # 仅模拟工具定位，禁止调用宿主 Go 或检查真实用户数据。
    function Find-InstalledHostChatTool([string]$Name) {
        $calls.Add($Name)
        if ($missingGo) { throw 'No installed Go' }
        return 'fixture go.exe'
    }
    # 检查参数边界和离线环境，测试中不启动外部进程。
    function Invoke-Tool([string]$Exe, [string[]]$Arguments, [hashtable]$Environment, [switch]$CaptureUtf8) {
        $expected = @(
            '-C', (Join-Path $Repo '代码/项目代码/项目代码/CLI'), 'run', '-buildvcs=false', '-mod=readonly', './cmd/jobsim-reset',
            '--phase', $expectedPhase, '--state', $State, '--deployment', $expectedDeployment
        )
        Assert-True ($Exe -ceq 'fixture go.exe' -and $CaptureUtf8 -and ($Arguments -join [char]0) -ceq ($expected -join [char]0)) 'CLI reset lost scope or split an argument.'
        Assert-True ($Environment.GOWORK -ceq 'off' -and $Environment.GOTOOLCHAIN -ceq 'local' -and $Environment.GOPROXY -ceq 'off' -and $Environment.GONOPROXY -ceq 'none') 'CLI reset permits network access.'
        Assert-True ($Environment.GOFLAGS -ceq '' -and $Environment.GOOS -ceq 'windows' -and $Environment.GOARCH -ceq $script:ToolArch) 'CLI reset accepted cross-compile overrides.'
        $calls.Add($expectedPhase)
        return 'fixture helper'
    }
    try {
        $env:APPDATA = Join-Path $Parent '隔离 AppData'
        $root = Join-Path $env:APPDATA 'JobsIM/CLI'
        $missingGo = $true
        Invoke-LocalCliReset check $expectedDeployment
        Invoke-LocalCliReset apply $expectedDeployment
        [IO.Directory]::CreateDirectory((Split-Path $root -Parent)) | Out-Null
        [IO.File]::WriteAllText($root, 'unrelated')
        Assert-Rejected { Invoke-LocalCliReset check $expectedDeployment }
        Assert-True ($calls.Count -eq 0 -and [IO.File]::ReadAllText($root) -ceq 'unrelated') 'Absent or invalid CLI path touched data or required Go.'
        [IO.File]::Delete($root)
        $target = Join-Path $Parent 'unrelated'
        [IO.Directory]::CreateDirectory($target) | Out-Null
        if ($IsWindows) {
            New-Item -Path $root -ItemType Junction -Target $target | Out-Null
        } else {
            [IO.Directory]::CreateSymbolicLink($root, $target) | Out-Null
        }
        Assert-Rejected { Invoke-LocalCliReset check $expectedDeployment }
        Assert-True ($calls.Count -eq 0) 'A linked CLI directory reached the helper.'
        [IO.Directory]::Delete($root)
        [IO.Directory]::CreateDirectory($root) | Out-Null
        Assert-Rejected { Invoke-LocalCliReset check $expectedDeployment }
        $missingGo = $false
        foreach ($expectedPhase in @('check','apply')) { Invoke-LocalCliReset $expectedPhase $expectedDeployment }
        Assert-True (($calls -join ' ') -ceq 'go go check go apply') 'Missing Go was silently skipped or helper phase was omitted.'
    } finally {
        $env:APPDATA = $originalAppData
    }
}
Test-Case 'Windows reset verifies CLI before SQL and retains a checkpoint until SQL, JetStream and CLI all finish' {
    . (Join-Path $Repo '部署/公共组件/数据库数据归零/reset.ps1')
    $Action = 'reset-database'
    $Yes = $false
    $NoBackup = $false
    $Roles = @('identity','message','journal')
    $deployment = '00000000-0000-0000-0000-000000000001'
    function Assert-ResetInstance {
        [pscustomobject]@{ origin = @{}; profile = @{ bin = 'fixture tools' }; deployment = $deployment }
    }
    # 模拟用户明确取消、备份或直接归零。
    function Read-DatabaseResetChoice {
        if ($scenario -eq 'cancel') { return $null }
        [pscustomobject]@{ backupRoot = $(if ($scenario -eq 'backup') { $Backups } else { '' }) }
    }
    # 备份分支使用隔离目录，无需访问宿主安装或真实实例。
    function Assert-StatePath {}
    # 跳过备份工具定位。
    function Find-OperationalTools {}
    # 在任何清理前模拟备份失败。
    function Backup-Instance { throw 'Synthetic backup failure' }
    function Request-HostStop {}
    function Stop-Backend {}
    function Require-Stopped {}
    function Stop-Nats {}
    function Wait-RunFinalization {}
    function Stop-ManagedPg {}
    function Start-ManagedPg {}
    function Enter-Transaction {}
    function Initialize-OwnedConsole {}
    function Seal-Origin {}
    $sqlCalls = [Collections.Generic.List[string]]::new()
    $cliCalls = [Collections.Generic.List[string]]::new()
    # 用阶段和断点核对顺序，不调用真实客户端。
    function Invoke-LocalCliReset([string]$Phase, [string]$Deployment) {
        $cliCalls.Add($Phase)
        Assert-True ($Deployment -ceq $expectedDeployment) 'The CLI helper targeted a different deployment.'
        if ($Phase -ceq 'check') {
            Assert-True ($sqlCalls.Count -eq 0) 'CLI preflight happened after SQL.'
        } else {
            Assert-True ([IO.File]::ReadAllText($pending) -ceq $Deployment -and !(Test-Path -LiteralPath $NatsStore)) 'CLI deletion ran without a checkpoint or before retiring JetStream.'
        }
        if ($scenario -ceq $Phase) { throw 'Synthetic CLI failure' }
    }
    $expectedDeployment = $deployment
    function Invoke-BusinessDatabaseReset([string]$Role, [string]$Deployment, [int]$Apply) {
        $sqlCalls.Add("${Role}:$Apply")
        if ($Apply -eq 1 -and $Role -ceq 'message' -and $scenario -ceq 'sql') { throw 'Synthetic SQL failure' }
    }
    foreach ($scenario in @('cancel','check','backup','sql','apply','retry','success')) {
        if ($scenario -ne 'retry') {
            New-FixtureState "reset-progress-$scenario"
            $NatsStore = Join-Path $State 'NatsStore'
            $NatsConfig = Join-Path $State 'Nats/nats.conf'
            [IO.Directory]::CreateDirectory($NatsStore) | Out-Null
            [IO.File]::WriteAllText((Join-Path $NatsStore 'fixture.txt'), 'synthetic JetStream data')
        }
        $pending = Join-Path $State 'Application/database-reset.pending'
        $sqlCalls.Clear()
        $cliCalls.Clear()
        $script:ResetCompleted = $false
        $lines = & {
            try { Reset-BusinessDatabases }
            catch { Write-Host $_.Exception.Message }
        } 6>&1
        $progress = $lines -join "`n"
        if ($scenario -in @('cancel','check','backup')) {
            $expectedCli = if ($scenario -eq 'cancel') { '' } else { 'check' }
            $expectedSql = if ($scenario -eq 'backup') { 'identity:0 message:0' } else { '' }
            $expectedMessage = @{cancel='已取消';check='Synthetic CLI failure';backup='Synthetic backup failure'}[$scenario]
            Assert-True ($progress.Contains($expectedMessage) -and !$progress.Contains('业务数据库归零完成')) 'Cancellation or failure did not reach the intended checkpoint.'
            Assert-True (($cliCalls -join ' ') -ceq $expectedCli -and ($sqlCalls -join ' ') -ceq $expectedSql) 'Canceled or failed preflight reached destructive work.'
            Assert-True (!(Test-Path -LiteralPath $pending) -and !$script:ResetCompleted -and (Test-Path -LiteralPath $NatsStore)) 'Failed preflight or backup altered state.'
            continue
        }
        Assert-True (($sqlCalls -join ' ') -ceq 'identity:0 message:0 identity:1 message:1') 'A real business role was skipped, repeated, or confused with journal.'
        Assert-True ($progress.Contains('核验业务库 2/2 message｜完成') -and $progress.Contains('清理业务库 1/2 identity｜完成')) 'Progress did not reflect verified or completed roles.'
        if ($scenario -eq 'sql') {
            Assert-True (($cliCalls -join ' ') -ceq 'check') 'SQL failed but CLI data was removed.'
            Assert-True ($progress.Contains('清理业务库 2/2 message｜失败') -and !$progress.Contains('隔离旧 JetStream｜开始')) 'Failure overstated the cleanup result.'
            Assert-True ((Test-Path -LiteralPath $pending) -and !$script:ResetCompleted) 'A partial cleanup lost its checkpoint.'
        } elseif ($scenario -eq 'apply') {
            Assert-True ($progress.Contains('清理本机 CLI SQLite｜失败') -and $progress.Contains('Synthetic CLI failure') -and !$progress.Contains('业务数据库归零完成')) 'CLI failure was reported as success.'
            Assert-True ((Test-Path -LiteralPath $pending) -and !$script:ResetCompleted) 'CLI failure lost the pending marker.'
        } else {
            Assert-True (($cliCalls -join ' ') -ceq 'check apply' -and $progress.Contains('清理本机 CLI SQLite｜完成')) 'CLI cleanup did not complete before success.'
            if ($scenario -eq 'retry') { Assert-True ($progress.Contains('继续上次')) 'A CLI failure could not resume.' }
            Assert-True ($progress.Contains('清理业务库 2/2 message｜完成') -and $progress.Contains('隔离旧 JetStream｜完成') -and $progress.Contains('业务数据库归零完成')) 'Completed cleanup missed an outcome.'
            Assert-True (!(Test-Path -LiteralPath $pending) -and $script:ResetCompleted) 'Completed cleanup left a checkpoint.'
        }
    }
}
$summary=[pscustomobject]@{scope='host-isolated PowerShell functions; Windows SID/ACL/process explicitly shimmed; real host inode/uid/link metadata substitutes Windows file identity';passed=@($results|Where-Object{$_.status -eq 'passed'}).Count;failed=@($results|Where-Object{$_.status -eq 'failed'}).Count;cases=$results.ToArray();windowsNativeExecuted=$false;fixture=$fixture}
if($ReportDirectory){[IO.Directory]::CreateDirectory($ReportDirectory)|Out-Null;[IO.File]::WriteAllText((Join-Path $ReportDirectory 'summary.json'),($summary|ConvertTo-Json -Depth 8))}
$summary|ConvertTo-Json -Depth 8
if($summary.failed){exit 1}
