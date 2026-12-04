# Offline: puertos/reloj ficticios. Nunca ejecutar el runner con Execute.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Import-Module (Join-Path $PSScriptRoot 'MinimalProbeControl.psm1') -Force
$script:passed = 0
function Assert {
    param([bool]$Condition, [string]$Message = 'Assertion failed')
    if (!$Condition) { throw $Message }
}
function Check {
    param([string]$Name, [scriptblock]$Body)
    & $Body
    $script:passed++
    Write-Output "PASS $Name"
}
function Reject {
    param([scriptblock]$Body)
    $rejected = $false
    try { & $Body | Out-Null } catch { $rejected = $true }
    Assert $rejected 'Expected rejection'
}
function New-Fixture {
    $state = @{ now = 0L; armAt = 0L; log = [Collections.Generic.List[string]]::new();
        xml = '<hierarchy><node package="com.example.alertafood" enabled="true" text="Verificar y limpiar prueba" bounds="[10,20][110,80]" /></hierarchy>' }
    $ports = @{
        AssertFresh = { $state.log.Add('fresh') }.GetNewClosure()
        InstallProbe = { $state.log.Add('install') }.GetNewClosure()
        OpenProbe = { $state.log.Add('open') }.GetNewClosure()
        IsArmed = { return [bool]($state.now -ge $state.armAt) }.GetNewClosure()
        HasArtifacts = { return $false }
        SendHome = { $state.log.Add('home') }.GetNewClosure()
        Observe = { param($WindowMs) $state.log.Add('observe'); $state.now += $WindowMs }.GetNewClosure()
        Collect = { $state.log.Add('collect'); return $true }.GetNewClosure()
        ReadCleanupUi = { $state.log.Add('ui'); return $state.xml }.GetNewClosure()
        TapCleanup = { param($X, $Y) $state.log.Add("tap:$X,$Y") }.GetNewClosure()
        IsCleaned = { return $true }
        RemoveTempUi = { $state.log.Add('remove') }.GetNewClosure()
        RestoreNormal = { $state.log.Add('restore') }.GetNewClosure()
        ConfirmNormal = { $state.log.Add('confirm'); return $true }.GetNewClosure()
        ClockMs = { return [long]$state.now }.GetNewClosure()
        DelayMs = { param($Milliseconds) $state.now += $Milliseconds }.GetNewClosure()
    }
    return @{ state = $state; ports = $ports }
}
function Run-Fixture {
    param($Fixture)
    $result = Invoke-MinimalProbeControl -Ports $Fixture.ports -ArmTimeoutMs 100 -ObserveMs 150 -CleanupTimeoutMs 20 -PollMs 10
    Assert (!$result.backgroundVerified)
    Assert (($result | ConvertTo-Json -Depth 8) -notmatch 'PRIVATE_SENTINEL')
    return $result
}
Check 'Late manual arm preserves full observation and exact order' {
    $f = New-Fixture; $f.state.armAt = 90L
    $r = Run-Fixture $f
    Assert ($r.armed -and $r.observationCompleted -and $r.cleanupConfirmed -and $r.normalRestored)
    Assert ($f.state.now -eq 240)
    Assert ($r.events[0].atMs -eq 90 -and $r.events[1].atMs -eq 90)
    Assert (($f.state.log -join '|') -eq 'fresh|install|open|home|observe|collect|open|ui|tap:60,50|collect|remove|restore|confirm')
}
Check 'Timeout without artifacts never taps or observes, restores normal' {
    $f = New-Fixture; $f.state.armAt = 1000L
    $r = Run-Fixture $f
    Assert ($r.failureStage -eq 'wait_arm' -and !$r.cleanupNeeded -and $r.normalRestored)
    Assert ($f.state.log -notcontains 'observe' -and $f.state.log -notcontains 'ui')
}
Check 'Interrupted arm with artifacts collects before cleanup' {
    $f = New-Fixture; $f.ports.IsArmed = { throw 'PRIVATE_SENTINEL' }; $f.ports.HasArtifacts = { $true }
    $r = Run-Fixture $f
    Assert ($r.failureStage -eq 'wait_arm' -and $r.cleanupConfirmed -and $r.normalRestored)
    Assert (($f.state.log -join '|') -match 'open\|collect\|open\|ui')
}
Check 'Preflight failure never installs or restores' {
    $f = New-Fixture; $f.ports.AssertFresh = { throw 'PRIVATE_SENTINEL' }
    $r = Run-Fixture $f
    Assert ($r.failureStage -eq 'preflight' -and !$r.installAttempted -and !$r.normalRestored)
    Assert ($f.state.log.Count -eq 0)
}
Check 'Ambiguous install failure still checks artifacts and restores' {
    $f = New-Fixture; $f.ports.InstallProbe = { throw 'PRIVATE_SENTINEL' }; $f.ports.HasArtifacts = { $true }
    $r = Run-Fixture $f
    Assert ($r.failureStage -eq 'install_probe' -and !$r.probeInstalled -and $r.cleanupConfirmed -and $r.normalRestored)
}
foreach ($port in @('OpenProbe', 'SendHome', 'Observe', 'Collect')) {
    Check "Failure $port preserves recovery and safe error type" {
        $f = New-Fixture; $f.ports[$port] = { throw 'PRIVATE_SENTINEL' }
        $r = Run-Fixture $f
        Assert ($null -ne $r.failureStage -and $r.normalRestored)
        $failed = @($r.events | Where-Object { $_.PSObject.Properties['errorType'] })
        Assert ($failed[0].errorType -eq 'RuntimeException')
        if ($port -eq 'Observe') { Assert (($f.state.log -join '|') -match 'home\|collect\|open\|ui') }
    }
}
Check 'Early capture completion is not a full observation' {
    $f = New-Fixture; $f.ports.Observe = {}
    $r = Run-Fixture $f
    Assert ($r.failureStage -eq 'observe' -and !$r.observationCompleted -and $r.cleanupConfirmed)
}
Check 'Missing results are absent evidence, never background success' {
    $f = New-Fixture; $f.ports.Collect = { $false }
    $r = Run-Fixture $f
    Assert (!$r.resultsPresentBeforeReopen -and $r.observationCompleted -and $r.cleanupConfirmed)
    Assert ($r.failureStage -eq 'collect_before_reopen')
    Assert ($r.failureCode -eq 'results_missing' -and $r.schema -eq 2)
}
Check 'Technical collection error differs from missing JSON' {
    $f = New-Fixture; $f.ports.Collect = { throw 'PRIVATE_SENTINEL' }
    $r = Run-Fixture $f
    Assert ($r.failureCode -eq 'technical_error' -and $r.normalRestored)
    Assert (@($r.events | Where-Object { $_.stage -eq 'collect_after_failure' -and $_.status -eq 'failed' }).Count -eq 1)
}
Check 'Process or stream timeout keeps recovery and closed classification' {
    foreach ($port in @('Observe', 'Collect')) {
        $f = New-Fixture; $f.ports[$port] = { throw [TimeoutException]::new('PRIVATE_SENTINEL') }
        $r = Run-Fixture $f
        Assert ($r.failureCode -eq 'operation_timeout' -and $r.normalRestored)
        Assert (($f.state.log -join '|') -match 'collect\|open\|ui|open\|ui')
    }
}
Check 'Stage timing records host gap without exporting action data' {
    $f = New-Fixture
    # Bind this closure to the fixture state, not any external process.
    $state = $f.state
    $f.ports.Collect = { $state.now += 500; $state.log.Add('collect'); return $false }.GetNewClosure()
    $r = Run-Fixture $f
    $timing = @($r.events | Where-Object { $_.stage -eq 'collect_before_reopen' -and $_.status -eq 'timing' })
    Assert ($timing.Count -eq 1 -and $timing[0].startAtMs -eq 150 -and $timing[0].endAtMs -eq 650)
    Assert ($timing[0].hostStartUtc -match 'Z$' -and $timing[0].hostEndUtc -match 'Z$')
    Assert ($r.normalRestored -and $r.cleanupConfirmed -and !$r.backgroundVerified)
}
Check 'Recovery-only error is never reported with failureCode none' {
    $f = New-Fixture; $f.ports.ReadCleanupUi = { throw [TimeoutException]::new('PRIVATE_SENTINEL') }
    $r = Run-Fixture $f
    Assert ($r.failureCode -eq 'recovery_failed' -and $r.normalRestored)
    $failure = @($r.events | Where-Object { $_.stage -eq 'read_cleanup_ui' -and $_.status -eq 'failed' })
    Assert ($failure[0].failureCode -eq 'operation_timeout')
}
Check 'Only allowlisted process codes survive to outcome with no messages' {
    foreach ($code in @('process_timeout', 'stream_timeout', 'process_start_failed', 'process_io_failed', 'process_exit_nonzero', 'PRIVATE_SENTINEL')) {
        $f = New-Fixture
        $selected = $code
        $f.ports.Collect = {
            $errorValue = [InvalidOperationException]::new('PRIVATE_SENTINEL')
            $errorValue.Data['probeFailureCode'] = $selected
            throw $errorValue
        }.GetNewClosure()
        $r = Run-Fixture $f
        $expected = if ($code -eq 'PRIVATE_SENTINEL') { 'technical_error' } else { $code }
        Assert ($r.failureCode -eq $expected -and $r.normalRestored)
    }
}
Check 'Best effort timing failure cannot prevent normal restoration' {
    $f = New-Fixture
    $state = $f.state
    $f.ports.RestoreNormal = { $state.log.Add('restore'); $state.now = -1L }.GetNewClosure()
    $f.ports.ClockMs = { if ($state.now -lt 0) { throw 'PRIVATE_SENTINEL' }; return [long]$state.now }.GetNewClosure()
    $r = Run-Fixture $f
    Assert ($r.normalRestored -and $f.state.log -contains 'restore')
}
foreach ($port in @('ReadCleanupUi', 'TapCleanup', 'IsCleaned', 'RemoveTempUi', 'RestoreNormal', 'ConfirmNormal', 'HasArtifacts')) {
    Check "Recovery failure $port retained without losing restoration attempt" {
        $f = New-Fixture; $f.ports[$port] = { throw 'PRIVATE_SENTINEL' }
        if ($port -eq 'HasArtifacts') { $f.state.armAt = 1000L }
        $r = Run-Fixture $f
        Assert (@($r.events | Where-Object { $_.PSObject.Properties['status'] -and $_.status -eq 'failed' }).Count -gt 0)
        if ($port -in @('RestoreNormal', 'ConfirmNormal')) { Assert (!$r.normalRestored) }
        else { Assert $r.normalRestored }
    }
}
Check 'Cleanup timeout and restoration false are not success' {
    $f = New-Fixture; $f.ports.IsCleaned = { $false }; $f.ports.ConfirmNormal = { $false }
    $r = Run-Fixture $f
    Assert (!$r.cleanupConfirmed -and !$r.normalRestored)
    Assert ($f.state.now -eq 170)
}
foreach ($port in @('IsArmed', 'HasArtifacts', 'Collect', 'IsCleaned', 'ConfirmNormal')) {
    Check "Strict boolean $port rejects string false, arrays and null" {
        foreach ($bad in @({ 'false' }, { $true; $false }, { $null })) {
            $f = New-Fixture; $f.ports[$port] = $bad
            if ($port -eq 'HasArtifacts') { $f.state.armAt = 1000L }
            $r = Run-Fixture $f
            Assert (@($r.events | Where-Object { $_.PSObject.Properties['status'] -and $_.status -eq 'failed' }).Count -gt 0)
            if ($port -eq 'ConfirmNormal') { Assert (!$r.normalRestored) }
        }
    }
}
Check 'Required ports validated before side effects' {
    $f = New-Fixture; $f.ports.Remove('Observe')
    Reject { Invoke-MinimalProbeControl -Ports $f.ports }
    Assert ($f.state.log.Count -eq 0)
}
Check 'Exact own enabled label matches text or content-desc' {
    $f = New-Fixture
    foreach ($xml in @($f.state.xml, ($f.state.xml -replace 'text=', 'content-desc='))) {
        $button = Get-MinimalProbeCleanupButton -Xml $xml
        Assert ($button.x -eq 60 -and $button.y -eq 50)
    }
}
Check 'Reject foreign disabled duplicate partial malformed or DTD UI' {
    $f = New-Fixture
    foreach ($xml in @(
        ($f.state.xml -replace 'com.example.alertafood', 'com.example.alertafood.other'),
        ($f.state.xml -replace 'enabled="true"', 'enabled="false"'),
        ($f.state.xml -replace 'Verificar y limpiar prueba', 'Verificar y limpiar prueba extra'),
        ($f.state.xml -replace '</hierarchy>', (($f.state.xml -replace '</?hierarchy>', '') + '</hierarchy>')),
        '<hierarchy>', '<!DOCTYPE hierarchy [<!ENTITY x "PRIVATE_SENTINEL">]><hierarchy>&x;</hierarchy>'
    )) { Reject { Get-MinimalProbeCleanupButton -Xml $xml } }
}
Check 'Reject zero reversed negative excessive and malformed bounds' {
    $f = New-Fixture
    foreach ($bounds in @('[0,0][0,0]', '[10,20][5,80]', '[-1,0][10,20]', '[0,0][16385,20]', '0,0,10,20')) {
        $xml = $f.state.xml.Replace('[10,20][110,80]', $bounds)
        Reject { Get-MinimalProbeCleanupButton -Xml $xml }
    }
}
Check 'Invalid cleanup UI does not tap but still restores' {
    $f = New-Fixture; $f.state.xml = '<hierarchy />'
    $r = Run-Fixture $f
    Assert (!$r.cleanupConfirmed -and $r.normalRestored)
    Assert (@($f.state.log | Where-Object { $_ -like 'tap:*' }).Count -eq 0)
}
Check 'AST syntax and assignment targets avoid read-only automatic variables' {
    $reserved = @('HOME', 'PID', 'PSVersionTable', 'Host', 'ExecutionContext', 'PSHOME', 'ShellId', 'true', 'false', 'null', 'input', 'args')
    foreach ($name in @('MinimalProbeControl.psm1', 'Invoke-MinimalProbe.ps1', 'MinimalProbeControl.Tests.ps1', 'BoundedProcess.psm1', 'BoundedProcess.Tests.ps1')) {
        $tokens = $null; $errors = $null
        $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot $name), [ref]$tokens, [ref]$errors)
        Assert ($errors.Count -eq 0) "Syntax: $name"
        foreach ($assignment in $ast.FindAll({ param($node) $node -is [Management.Automation.Language.AssignmentStatementAst] }, $true)) {
            if ($assignment.Left -is [Management.Automation.Language.VariableExpressionAst]) {
                $variableName = ($assignment.Left.VariablePath.UserPath -split ':')[-1]
                Assert ($reserved -notcontains $variableName) "Reserved assignment: $name"
            }
        }
        $bytes = [IO.File]::ReadAllBytes((Join-Path $PSScriptRoot $name))
        [Text.UTF8Encoding]::new($false, $true).GetString($bytes) | Out-Null
        if (@($bytes | Where-Object { $_ -gt 127 }).Count -gt 0) {
            Assert ($bytes[0] -eq 239 -and $bytes[1] -eq 187 -and $bytes[2] -eq 191) "UTF8 BOM required for Windows PowerShell: $name"
        }
    }
}
Check 'Runner default guard performs no file creation or ADB' {
    $destination = Join-Path $PSScriptRoot 'NO_CREAR_EN_PRUEBA'
    Assert (!(Test-Path -LiteralPath $destination))
    $answer = & (Join-Path $PSScriptRoot 'Invoke-MinimalProbe.ps1') -AdbPath 'DO_NOT_RUN.exe' -OutputDirectory $destination
    Assert ($answer -match 'PREPARADO')
    Assert (!(Test-Path -LiteralPath $destination))
}
# Adaptadores reales extraidos por AST: no ejecutar preflight/instalacion del runner.
# Todas sus llamadas externas se sustituyen ANTES de invocar los puertos.
$tokens = $null; $errors = $null
$runnerAst = [Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'Invoke-MinimalProbe.ps1'), [ref]$tokens, [ref]$errors)
foreach ($definition in $runnerAst.FindAll({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] }, $false)) {
    . ([scriptblock]::Create($definition.Extent.Text))
}
$portAssignment = @($runnerAst.FindAll({ param($node)
    $node -is [Management.Automation.Language.AssignmentStatementAst] -and $node.Left.Extent.Text -eq '$ports'
}, $false))
Assert ($portAssignment.Count -eq 1)
$portSource = $portAssignment[0].Extent.Text.Replace('$PSScriptRoot', ("'" + $PSScriptRoot.Replace("'", "''") + "'"))
. ([scriptblock]::Create($portSource))
$Run = 'f2_09_probe_1796304883750002'; $Device = 'FAKE_OFFLINE'; $package = 'com.example.alertafood'
$uiPath = "/data/local/tmp/${Run}_minimal_ui.xml"; $destination = 'NO_WRITE_OFFLINE'
$AdbPath = 'FAKE_ADB_NEVER_RUN.exe'; $runtime = @{ uiCreated = $false; expectedPid = 4244 }
$script:reply = @{ code = 0; text = 'device' }
$script:calls = [Collections.Generic.List[object]]::new()
function Read-ControlAdb {
    param([string[]]$Arguments, [int]$TimeoutMs = 30000)
    $script:calls.Add(@($Arguments))
    if ($Arguments[0] -eq 'get-state') { return [pscustomobject]@{ code = 0; text = 'device' } }
    return [pscustomobject]$script:reply
}
function Invoke-ControlProcess {
    param([string]$Executable, [string[]]$Arguments, [int]$TimeoutMs)
    $script:calls.Add([pscustomobject]@{ executable = $Executable; arguments = $Arguments; timeout = $TimeoutMs })
    return [pscustomobject]$script:reply
}
Check 'Observation adapter forwards full duration custom ADB and bounded child timeout' {
    $script:calls.Clear(); $script:reply = @{ code = 0; text = '' }
    & $ports.Observe 150000
    $call = $script:calls[0]
    Assert ($call.executable -eq 'powershell.exe' -and $call.timeout -eq 210000)
    Assert ($call.arguments -contains '150' -and $call.arguments -contains $AdbPath)
    Assert ($call.arguments -contains '-AdbPath')
    Assert ($call.arguments -contains '-ExpectedPid' -and $call.arguments -contains '4244')
    $script:reply.code = 124
    Reject { & $ports.Observe 150000 }
}
Check 'Reply adapter distinguishes process stream timeout from nonzero exit' {
    foreach ($code in @('process_timeout', 'stream_timeout')) {
        $caught = $false
        try { Assert-ControlReply ([pscustomobject]@{ code = 124; text = 'PRIVATE_SENTINEL'; failureCode = $code }) }
        catch { $caught = $_.Exception -is [TimeoutException] -and $_.Exception.Data['probeFailureCode'] -ceq $code }
        Assert $caught
    }
    $caught = $false
    try { Assert-ControlReply ([pscustomobject]@{ code = 7; text = 'PRIVATE_SENTINEL'; failureCode = 'process_exit_nonzero' }) }
    catch { $caught = $_.Exception -is [InvalidOperationException] }
    Assert $caught
}
Check 'Capture adapter uses shared bounded process without native ADB invocation' {
    $captureTokens = $null; $captureErrors = $null
    $captureAst = [Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'Capture-JobSnapshot.ps1'), [ref]$captureTokens, [ref]$captureErrors)
    $definition = @($captureAst.FindAll({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Read-ProbeAdb' }, $false))[0]
    . ([scriptblock]::Create($definition.Extent.Text))
    function Invoke-ProbeBoundedProcess {
        param([string]$Executable, [string[]]$Arguments, [int]$TimeoutMs)
        Assert ($Executable -eq 'FAKE_ADB_NEVER_RUN.exe' -and $TimeoutMs -eq 5000)
        Assert ($Arguments[0] -eq '-s' -and $Arguments[1] -eq 'FAKE_OFFLINE')
        return [pscustomobject]@{ code = 124; text = ''; failureCode = 'stream_timeout' }
    }
    $answer = Read-ProbeAdb -Arguments @('get-state')
    Assert ($answer.exitCode -eq 124 -and $answer.text -eq '')
}
Check 'SendHome pins typed armed marker PID before issuing HOME' {
    $script:calls.Clear()
    $script:reply = @{code=0;text=([pscustomobject]@{input=[pscustomobject]@{run=$Run;stage='first'};state='armed';originProcessId=4321} | ConvertTo-Json -Depth 5)}
    & $ports.SendHome
    Assert ($runtime.expectedPid -eq 4321 -and $script:calls.Count -eq 2)
    Assert ($script:calls[0] -contains 'run-as' -and $script:calls[1] -contains 'KEYCODE_HOME')
    $runtime.expectedPid = 4244
}
Check 'Invalid armed marker identity never sends HOME or starts observation' {
    foreach ($origin in @('4321',0,-1,2147483648,$true,$null)) {
        $script:calls.Clear()
        $script:reply = @{code=0;text=([pscustomobject]@{input=[pscustomobject]@{run=$Run;stage='first'};state='armed';originProcessId=$origin} | ConvertTo-Json -Depth 5)}
        Reject { & $ports.SendHome }
        Assert (@($script:calls | Where-Object {$_ -contains 'KEYCODE_HOME'}).Count -eq 0)
    }
    Reject { & $ports.Observe 150000 }
    $runtime.expectedPid = 4244
}
Check 'Arm adapter requires exact own event filename, never suffix prefix or stale phase' {
    foreach ($text in @("prefix_${Run}_first_controller_1_1_armed.json", "${Run}_first_controller_1_1_armed.json.old", "${Run}_second_controller_1_1_armed.json")) {
        $script:reply = @{ code = 0; text = $text }
        Assert (!(& $ports.IsArmed))
    }
    $script:reply.text = "other.json`r`n${Run}_first_controller_1_1_armed.json`r`n"
    Assert (& $ports.IsArmed)
}
Check 'Artifact adapter distinguishes absence from query failure' {
    $script:reply = @{ code = 1; text = '' }
    Assert (!(Test-ControlArtifacts))
    $script:reply.code = 0
    Assert (Test-ControlArtifacts)
    $script:reply.code = 124
    Reject { Test-ControlArtifacts }
}
Check 'Failed UI dump still marks temporary XML for removal' {
    $script:reply = @{ code = 0; text = 'topResumedActivity com.example.alertafood/.MainActivity' }
    # First activity succeeds, dump fails; scoped override never calls ADB.
    function Read-ControlAdb {
        param([string[]]$Arguments)
        if ($Arguments -contains 'dumpsys') { return [pscustomobject]@{ code = 0; text = 'topResumedActivity com.example.alertafood/.MainActivity' } }
        return [pscustomobject]@{ code = 124; text = 'PRIVATE_SENTINEL' }
    }
    Reject { & $ports.ReadCleanupUi }
    Assert $runtime.uiCreated
}
Check 'Normal foreground confirmation requires own package and successful query' {
    $script:reply = @{ code = 0; text = 'ResumedActivity com.example.alertafood.other/.MainActivity' }
    Assert (!(& $ports.ConfirmNormal))
    $script:reply.text = 'ResumedActivity com.example.alertafood/.MainActivity'
    Assert (& $ports.ConfirmNormal)
    $script:reply.code = 124
    Reject { & $ports.ConfirmNormal }
}
Check 'Runner refuses apparent success when any recovery event failed' {
    $guard = @($runnerAst.EndBlock.Statements | Where-Object { $_ -is [Management.Automation.Language.IfStatementAst] })[-1]
    $outcome = [pscustomobject]@{ failureStage = $null; installAttempted = $true; normalRestored = $true;
        cleanupNeeded = $true; cleanupConfirmed = $true; events = @([pscustomobject]@{ status = 'failed' }) }
    Reject { & ([scriptblock]::Create($guard.Extent.Text)) }
}
Check 'Bootstrap filenames are exact own-run native or Dart only, no partials or paths' {
    $native = "${Run}_native_123_$('a' * 32)_1_native_started.json"
    $dart = "${Run}_bootstrap_123_$('b' * 32)_2_dispatcherEntered.json"
    $text = @($native, $dart, $native, "$native.pending", "../$native", "prefix_$dart", ($dart -replace $Run, 'f2_09_probe_1796000000000009')) -join "`r`n"
    $names = @(Get-ControlBootstrapFiles -Text $text -OwnRun $Run)
    Assert ($names.Count -eq 2 -and $names -contains $native -and $names -contains $dart)
}
Check 'Bootstrap collection bounded to own 512 files' {
    $text = (1..513 | ForEach-Object { "${Run}_native_123_$('a' * 32)_${_}_native_started.json" }) -join "`n"
    Reject { Get-ControlBootstrapFiles -Text $text -OwnRun $Run }
}
Write-Output "MINIMAL_OFFLINE_TESTS_PASSED=$script:passed; simulated ports only, no ADB."
