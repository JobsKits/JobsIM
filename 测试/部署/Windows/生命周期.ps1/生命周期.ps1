#requires -Version 7.4
# Created by Jobs on 2026年11月18日，星期三.
# Host-isolated function tests only; never launch, stop or undeploy a user instance.
[CmdletBinding()]
param([string]$ReportDirectory='')
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$Repo=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../../..'))
$source=Join-Path $Repo '部署/Windows/Deployment/【Windows】部署.ps1/【Windows】部署.ps1'
$other=Join-Path $Repo '部署/Windows/Undeployment/【Windows】反部署.ps1/【Windows】反部署.ps1'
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
$script:QrTerminalPresented=$false
$script:DeploymentProgress=$null;$script:Origin=$null;$script:Lock=$null;$script:NgrokCaShare=$false;$script:BindAddress='127.0.0.1';$script:FzfExecutable='';$script:Mode='local';$script:PublicURL='https://127.0.0.1:9443';$script:HttpsPort=9443;$script:RepoId='host-fixture';$script:ToolArch='amd64';$script:DatabaseURLs=@{};$script:Roles=@('identity','directory','conversation','message','media','control','sync','journal');$script:DataChoice='clear'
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
    $website=Join-Path $Repo '代码/项目官网'
    foreach ($folder in @($web,(Join-Path $backend 'cmd/jobsimd'),$website)) {
        [IO.Directory]::CreateDirectory($folder) | Out-Null
    }
    foreach ($file in @((Join-Path $web 'package.json'),(Join-Path $web 'package-lock.json'),(Join-Path $backend 'go.mod'),
        (Join-Path $backend 'cmd/jobsimd/main.go'),(Join-Path $website 'index.html'))) {
        [IO.File]::WriteAllText($file, 'isolated test fixture')
    }
    Assert-Rejected { Assert-DeploymentSources }
    Assert-True (!(Test-Path -LiteralPath $State)) 'Failed preflight created instance state.'
    [IO.File]::WriteAllText((Join-Path $website 'style.css'), 'body {}')
    Assert-Rejected { Assert-DeploymentSources }
    [IO.File]::WriteAllText((Join-Path $website 'signal-valley.webp'), 'isolated test image')
    Assert-DeploymentSources
    Assert-True (!(Test-Path -LiteralPath $State)) 'Passed preflight created instance state.'
}
Test-Case 'verified Web page URLs are published together only after every strict probe' {
    New-FixtureState 'web-page-probes'
    $script:PublicURL='https://fixture.example:9443'
    $AccessMode='lan'
    $Curl='fixture curl'
    $script:HealthResolve=@('--resolve','fixture.example:9443:127.0.0.1')
    $routes=[Collections.Generic.List[string]]::new()
    $failure=$true
    $logs=Join-Path $State 'Logs'
    [IO.Directory]::CreateDirectory($logs)|Out-Null
    $log=Join-Path $logs 'frontend-build.log'
    function Invoke-Tool([string]$Exe,[string[]]$Arguments,[switch]$CaptureUtf8) {
        Assert-True ($Exe -ceq $Curl -and $CaptureUtf8 -and $Arguments -contains '--cacert' -and
            $Arguments -contains (Join-Path $State 'TLS/ca.crt') -and $Arguments -contains '%{http_code}' -and
            $Arguments -notcontains '--insecure') 'Web page probe dropped strict TLS or status handling.'
        $routes.Add($Arguments[-1])
        if ($failure -and $Arguments[-1].EndsWith('/website/signal-valley.webp')) { return '302' }
        return '200'
    }
    Assert-Rejected { Write-PublishedWebEntries }
    Assert-True (!(Test-Path -LiteralPath $log) -and $routes.Count -eq 4) 'A partial set of URLs was published.'
    $routes.Clear()
    $failure=$false
    Write-PublishedWebEntries
    $actual=@(Get-Content -LiteralPath $log)
    Assert-True (($routes -join ',') -ceq "$PublicURL/,$PublicURL/admin/,$PublicURL/website/,$PublicURL/website/signal-valley.webp" -and
        ($actual -join ',') -ceq "前端 Web：$PublicURL/,后端管理：$PublicURL/admin/,项目官网：$PublicURL/website/") 'Verified routes were not printed with the correct labels.'
}
Test-Case 'Website opens only after the desktop HTTPS trust probe passes' {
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
    Assert-True ($opened.Count -eq 0 -and $probes[0] -ceq "$origin/website/" -and
        ($notice -join ' ') -match 'TLS[\\/]ca\.crt.*TEST:FINGERPRINT.*certmgr\.msc') 'Untrusted local website opened or lacked its CA instructions.'
    $trusted=$true
    Open-WebEntry '/website/'
    Assert-True ($opened.Count -eq 1 -and $opened[0] -ceq "$origin/website/") 'Retry did not open the verified HTTPS website.'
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
    $url=Start-QuickTunnel
    Assert-True ($url -ceq 'https://host-fixture.trycloudflare.com') 'Tunnel did not use the current log address.'
    Assert-True ('--origin-ca-pool' -in $captured -and '--origin-server-name' -in $captured -and '--protocol' -in $captured -and 'http2' -in $captured -and '192.168.50.77' -in $captured -and 'https://192.168.50.77:9443' -in $captured) 'Missing origin CA/SAN verification.'
    Assert-True ('--no-tls-verify' -notin $captured) 'Tunnel verification was bypassed.'
    Assert-True ((Get-Content -LiteralPath (Join-Path $State 'Secrets/quick-session.yml') -Raw).Trim() -ceq '{}') 'Existing tunnel account config leaked into session.'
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
    function Test-ToolCandidate([string]$Path,[string]$ToolName,[string]$Target=''){return $true}
    function Install-VerifiedTool($Asset){throw 'Local menu must not download in this explicit host fixture.'}
    function Get-WifiPrivateIPv4 { return '192.168.50.7' }
    function Select-KeyboardChoice([string[]]$Items,[string]$Header){
        $script:selectionCount++
        if($selectionCount -eq 1){return 'local'}
        if($selectionCount -eq 2){return '192.168.50.7'}
        Assert-True ($Items[0].StartsWith('lan|')) 'LAN-only delivery was not the default.'
        return 'lan'
    }
    Select-RunMode
    Assert-True ($Mode -ceq 'local' -and $AccessMode -ceq 'lan' -and $selectionCount -eq 3 -and !$NgrokCaShare -and $PublicURL -ceq 'https://192.168.50.7:9443') 'LAN selection required optional public setup.'
    $script:ToolArch='amd64'
}
Test-Case 'frontend receipt requires exact instance identity and explicit verified endpoint port' {
    New-FixtureState 'frontend-build-receipt'
    [IO.Directory]::CreateDirectory((Join-Path $State 'Logs')) | Out-Null
    $id='5a0fe267-2362-413e-b85b-6b73b3ebd9fd'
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
    $script:Mode='local';$script:AccessMode='loopback';$script:PublicURL='https://127.0.0.1:9443'
}
Test-Case 'Quick start failure and late exit recover strict local origin while explicit retry can publish a new public origin' {
    New-FixtureState 'quick-recover';[IO.Directory]::CreateDirectory((Join-Path $State 'Logs'))|Out-Null;$script:Mode='local';$script:AccessMode='lan';$script:BindAddress='192.168.50.7';$script:Cloudflared='fixture-tool';$script:PublicURL='https://192.168.50.7:9443';$script:BackendArguments=@('fixture-only');$script:BackendEnvironment=@{};$script:ExpectedDeploymentId='fixture-deployment';$script:CaFingerprint='fixture-origin-ca';$script:TunnelProcess=$null;$script:ActiveBackend=[pscustomobject]@{HasExited=$false;ExitCode=0};$script:RecoveringTunnel=$false
    Write-PrivateJson (Join-Path $State 'bootstrap.json') @{deploymentId='fixture-deployment';protocolVersion='1'}
    $script:strictChecks=0;$script:qrRetired=0
    function Stop-Tunnel{}
    function Select-KeyboardChoice([string[]]$Options,[string]$Header){return 'public'}
    function Assert-PublicOrigin([string]$Origin,[string]$Id){Assert-True ($Id -ceq 'fixture-deployment') 'Wrong deployment checked.'}
    function Invoke-Capture([string]$Exe,[string[]]$Arguments,[int]$Seconds=30){return [pscustomobject]@{code=0;text='origin-ca-pool origin-server-name no-autoupdate protocol'}}
    $script:Curl='fixture-curl';$script:RunId='quick-resume-fixture';$script:HealthResolve=@()
    function Invoke-Tool([string]$Exe,[string[]]$Arguments,[switch]$CaptureUtf8) {
        Assert-True ($Exe -ceq $Curl -and $CaptureUtf8 -and $Arguments[-1] -in @("$PublicURL/","$PublicURL/admin/","$PublicURL/website/","$PublicURL/website/signal-valley.webp")) 'Unexpected transport call during access recovery.'
        return '200'
    }
    function Start-BackendProcess([string[]]$Arguments,[hashtable]$Environment){Write-PrivateJson (Join-Path $State 'bootstrap.json') @{deploymentId='fixture-deployment';protocolVersion='1'};return [pscustomobject]@{HasExited=$false;ExitCode=0}}
    function Wait-BackendReady($Server,[bool]$Public=$false){$script:strictChecks++}
    function New-AccessQR{}
    function Expire-AccessQR{$script:qrRetired++}
    $script:tunnelLaunches=0
    function Test-CloudflareNetwork { return $false }
    function Start-QuickTunnel { $script:tunnelLaunches++; throw 'explicit injected start failure' }
    Assert-True (!(Try-EnableQuick) -and $tunnelLaunches -eq 0) 'Failed network preflight reached launch.'
    function Test-CloudflareNetwork { return $true }
    Assert-True (!(Try-EnableQuick) -and $tunnelLaunches -eq 1) 'Failed public setup was reported successful.'
    Assert-True ($AccessMode -ceq 'lan' -and $PublicURL -ceq 'https://192.168.50.7:9443' -and !$ActiveBackend.HasExited) 'Healthy LAN service was discarded.'
    function Start-QuickTunnel{return 'https://fresh-fixture.trycloudflare.com'}
    $published=@(Try-EnableQuick 6>&1)
    Assert-True ($published[-1] -eq $true -and ($published -join ' ').Contains('「导入部署地址」')) 'Explicit successful retry did not publish the phone import guidance.'
    Assert-True ($BackendEnvironment.JOBS_IM_PUBLIC_URL -ceq 'https://fresh-fixture.trycloudflare.com') 'BFF origin did not follow its real public URL.'
    $public=Get-Content -LiteralPath (Join-Path $State 'connection.json') -Raw|ConvertFrom-Json
    Assert-True ($public.tlsTrust -ceq 'system' -and $public.url -ceq $PublicURL) 'Public descriptor used private-origin trust or a stale URL.'
    $script:TunnelProcess=[pscustomobject]@{HasExited=$true}
    $recovered=@(Recover-TunnelToLocal 'explicit late-exit fixture' 6>&1)
    $recoveredText=$recovered -join ' '
    Assert-True ($recoveredText.Contains((Join-Path $State 'connection.json')) -and $recoveredText.Contains('「导入部署地址」')) 'LAN recovery lost the descriptor path or phone import.'
    $local=Get-Content -LiteralPath (Join-Path $State 'connection.json') -Raw|ConvertFrom-Json
    Assert-True ($AccessMode -ceq 'lan' -and $local.caSha256 -ceq 'fixture-origin-ca' -and !$ActiveBackend.HasExited -and $strictChecks -ge 3 -and $qrRetired -ge 3) 'Late failure did not retire public access and retain strict local service.'
    Assert-True ((Get-Content -LiteralPath (Join-Path $State 'Application/message.txt') -Raw) -ceq 'fixture-message') 'Origin switching changed message data.'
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
}
Test-Case 'Windows internal loopback skips encoder and QR menu even if a stale page path exists' {
    New-FixtureState 'loopback-without-qr'
    $script:Mode='local';$script:AccessMode='loopback';$script:PublicURL='https://127.0.0.1:9443'
    $script:QrBinary='';$script:QrPage='fixture-old-page';$script:TunnelProcess=$null
    function Invoke-Tool { throw 'Loopback unexpectedly called an external tool.' }
    function Select-KeyboardChoice([string[]]$Items,[string]$Header) {
        Assert-True ($Items[0].StartsWith('public|') -and !($Items -match '^qr\|')) 'Loopback menu has an invalid item.'
        return 'stop'
    }
    New-AccessQR
    Wait-InstanceSession ([pscustomobject]@{HasExited=$false})
    Assert-True (!$QrBinary -and !(Test-Path -LiteralPath (Join-Path $State 'AccessQR'))) 'Loopback staged a QR binary or page.'
    $script:AccessMode='quick';$script:PublicURL='https://fixture.trycloudflare.com'
    Assert-True (Test-AccessQR) 'Valid Quick origin lost its QR eligibility.'
}
Test-Case 'Windows QR menu redisplays the current origin without opening a viewer or rebuilding' {
    New-FixtureState 'terminal-qr'
    $script:Mode='local';$script:AccessMode='lan';$script:PublicURL='https://192.168.50.77:9443'
    $script:QrBinary='';$script:QrPage='';$script:TunnelProcess=$null;$script:Go='fixture-go'
    $invocations=[Collections.Generic.List[object]]::new()
    $viewerCalls=[Collections.Generic.List[object]]::new()
    $server=[pscustomobject]@{HasExited=$false;ExitCode=0}
    $lines="访问地址：$PublicURL`n离线文件：01.png`n"
    function Invoke-Tool([string]$Exe,[string[]]$Arguments,[hashtable]$Environment,[switch]$CaptureUtf8) {
        $invocations.Add([pscustomobject]@{Exe=$Exe;Arguments=$Arguments;Capture=$CaptureUtf8.IsPresent})
        if ($CaptureUtf8) {
            [IO.File]::WriteAllText((Join-Path $Arguments[1] 'index.html'),'fixture page')
            return $lines
        }
    }
    function Start-Process { $viewerCalls.Add($args) }
    function Select-KeyboardChoice([string[]]$Items,[string]$Header) {
        Assert-True ($Items -contains 'qr|在终端重新显示二维码') 'QR menu does not offer terminal redisplay.'
        $server.HasExited=$true
        return 'qr'
    }
    $originalTerm=$env:TERM
    try {
        $env:TERM='dumb'
        New-AccessQR
        # Exercise the same menu selection even if this fixture is run in a console.
        $script:QrTerminalPresented=$false
        Wait-InstanceSession $server
    } finally {
        $env:TERM=$originalTerm
    }
    Assert-True ($viewerCalls.Count -eq 0) 'The QR action opened an external viewer.'
    Assert-True ($invocations.Count -eq 3 -and !$invocations[0].Capture -and $invocations[0].Arguments -contains 'build') 'The encoder was never built or rebuilt on redisplay.'
    foreach ($render in $invocations[1],$invocations[2]) {
        $widthIndex=[Array]::IndexOf($render.Arguments,'--terminal-width')
        Assert-True ($render.Exe -ceq $QrBinary -and $render.Capture -and $widthIndex -ge 0 -and $render.Arguments -notcontains '--ansi') 'Dumb terminal requested ANSI or did not capture UTF-8.'
        if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected) {
            Assert-True ($render.Arguments[$widthIndex+1] -ceq '0') 'Redirected terminal requested a visual frame.'
        }
        Assert-True (($render.Arguments -match ('\|'+[regex]::Escape($PublicURL)+'$')).Count -eq 1) 'QR rendering did not use the active origin.'
    }
    Assert-True ((Test-Path -LiteralPath $QrPage) -and [IO.File]::ReadAllText((Join-Path $State 'AccessQR/terminal-output.txt')) -ceq $lines) 'The offline file and plain terminal record were not preserved.'
}
Test-Case 'Windows LAN chooses and logs an explicit Wi-Fi IP before offering separately confirmed Quick' {
    New-FixtureState 'lan-guidance'
    $script:Mode='local';$script:PublicURL='https://127.0.0.1:9443';$script:BindAddress='127.0.0.1';$script:AccessMode='loopback'
    $script:CaFingerprint='FIXTURE-ONLY';$script:QrPage='';$script:TunnelProcess=$null
    $script:QrTerminalPresented=$false
    [IO.Directory]::CreateDirectory((Join-Path $State 'Logs'))|Out-Null
    function Get-WifiPrivateIPv4 { return '192.168.50.77' }
    function Select-KeyboardChoice([string[]]$Items,[string]$Header) {
        if ($Items[0].StartsWith('192.168.50.77|')) { return '192.168.50.77' }
        if ($Items[0].StartsWith('lan|')) { return 'lan' }
        Assert-True (($Items -match '^retry\|') -and !($Items -match '^qr\|') -and $Header.Contains('connection.json')) 'LAN menu lost guidance, separate tunnel operation, or exposed a nonexistent QR page.'
        return 'stop'
    }
    Select-LocalAccess
    Assert-True ($AccessMode -eq 'lan' -and $BindAddress -eq '192.168.50.77' -and $PublicURL -eq 'https://192.168.50.77:9443' -and (Test-AccessQR)) 'LAN did not use the selected address.'
    Wait-InstanceSession ([pscustomobject]@{HasExited=$false})
    Write-PhoneSetup
    $log=Get-Content -LiteralPath (Join-Path $State 'Logs/phone-setup.log') -Raw
    Assert-True ($log.Contains($PublicURL) -and $log.Contains((Join-Path $State 'TLS/ca.crt')) -and $log.Contains((Join-Path $State 'connection.json')) -and $log.Contains('「导入部署地址」') -and $log.Contains($CaFingerprint) -and !$log.Contains([char]27)) 'Phone setup failed to preserve plain actual URL and CA identity.'
    function Get-WifiPrivateIPv4 { return }
    Assert-Rejected { Select-LocalAccess }
}
Test-Case 'Windows LAN publishes one fresh handoff and probes both strict HTTPS files before advertising' {
    New-FixtureState 'lan-file-handoff'
    $script:Mode='local';$script:AccessMode='lan';$script:PublicURL='https://192.168.50.77:9443'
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
        Assert-True ((Get-FileHash -LiteralPath (Get-LanHandoffFile)).Hash -ceq (Get-FileHash -LiteralPath $descriptor).Hash) 'Gateway was probed before the current exact descriptor was published.'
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
        $log.Contains($descriptor) -and $log.Contains((Join-Path $State 'TLS/ca.crt')) -and !$log.Contains([char]27)) 'Verified download or direct transfer guidance was incomplete.'
    Assert-True ((Get-Content -LiteralPath $handoff -Raw|ConvertFrom-Json).url -ceq $PublicURL) 'The download retained a stale address.'
    Remove-LanHandoff
    Assert-True (!(Test-Path -LiteralPath (Split-Path $handoff -Parent)) -and (Test-Path -LiteralPath $descriptor)) 'Session cleanup touched persistent state or left the live handoff file.'
    $script:RunId=[Guid]::NewGuid().ToString('N');$script:HandoffAvailable=$false
    $process=Start-BackendProcess @('--fixture') $caller
    $process.Dispose()
    $fallback=(Publish-CurrentConnection -SkipQR 6>&1) -join ' '
    Assert-True ($fallback.Contains('本轮 HTTPS 文件下载未就绪') -and $fallback.Contains($descriptor) -and
        $fallback.Contains((Join-Path $State 'TLS/ca.crt')) -and !$fallback.Contains('/api/deployment/')) 'An unready download did not leave direct two-file transfer available.'
    Remove-LanHandoff
    foreach ($route in 'loopback','quick','server') {
        $script:Mode=if($route -eq 'server'){'server'}else{'local'}
        $script:AccessMode=$route
        $process=Start-BackendProcess @('--fixture') $caller
        $process.Dispose()
        Assert-True (!$script:HandoffLaunchEnvironment.ContainsKey('JOBS_IM_LAN_CONNECTION_FILE')) 'A non-LAN launch received a file download override.'
    }
}
Test-Case 'Windows LAN issues a strict SAN certificate and leaves original TLS unchanged' {
    New-FixtureState 'lan-certificate'
    $script:Mode='local';$script:AccessMode='loopback';$script:BindAddress='127.0.0.1';$script:LanTLSDirectory=''
    function Get-FreeDiskBytes([string]$Path){ return 8L*1024*1024*1024 }
    $script:OpenSSL=if($env:JOBS_IM_OPENSSL){$env:JOBS_IM_OPENSSL}else{(Get-Command openssl -CommandType Application|Select-Object -First 1).Source}
    $tls=Join-Path $State 'TLS'
    [IO.Directory]::CreateDirectory($tls)|Out-Null
    Prepare-TLS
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
$summary=[pscustomobject]@{scope='host-isolated PowerShell functions; Windows SID/ACL/process explicitly shimmed; real host inode/uid/link metadata substitutes Windows file identity';passed=@($results|Where-Object{$_.status -eq 'passed'}).Count;failed=@($results|Where-Object{$_.status -eq 'failed'}).Count;cases=$results.ToArray();windowsNativeExecuted=$false;fixture=$fixture}
if($ReportDirectory){[IO.Directory]::CreateDirectory($ReportDirectory)|Out-Null;[IO.File]::WriteAllText((Join-Path $ReportDirectory 'summary.json'),($summary|ConvertTo-Json -Depth 8))}
$summary|ConvertTo-Json -Depth 8
if($summary.failed){exit 1}
