# All queries, clocks and saves are mocked. No Execute, ADB or device access.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Import-Module (Join-Path $PSScriptRoot 'ProbeCapture.psm1') -Force
$script:passed = 0
function Assert { param([bool]$Value) if (!$Value) { throw 'Capture assertion failed' } }
function Check { param([string]$Name,[scriptblock]$Body) & $Body; $script:passed++; Write-Output "PASS $Name" }
function Fake-Process {
    param([int]$Number = 4244)
    return @"
ACTIVITY MANAGER RUNNING PROCESSES (dumpsys activity processes)
  All known processes:
  *APP* UID 10208 ProcessRecord{abcd ${Number}:com.example.alertafood/u0a208}
    user #0 uid=10208 gids={}
    packageList={com.example.alertafood}
    pid=$Number
    cached=true empty=true
    curProcState=19 mRepProcState=19 setProcState=19 lastStateTime=0
    hasPendingCompaction=false isFreezeExempt=false isPendingFreeze=false isFrozen=true
    PRIVATE_SENTINEL=not_exported
  End:
"@
}
function Fixture {
    $state = @{ now = 0L; cost = 1L; calls = [Collections.Generic.List[object]]::new();
        saves = [Collections.Generic.List[object]]::new(); delays = [Collections.Generic.List[int]]::new();
        process = (Fake-Process); processCode = 0; jobs = "Registered 0 jobs:`nPending queue:`n" }
    $ports = @{
        Query = {
            param([string[]]$Arguments,[int]$TimeoutMs)
            $state.calls.Add([pscustomobject]@{args=@($Arguments);budget=$TimeoutMs;at=$state.now})
            $state.now += $state.cost
            if ($Arguments[0] -eq 'get-state') { return [pscustomobject]@{code=0;text='device'} }
            if ($Arguments -contains 'processes') { return [pscustomobject]@{code=$state.processCode;text=$state.process} }
            if ($Arguments -contains 'get-job-state') { return [pscustomobject]@{code=0;text='waiting'} }
            return [pscustomobject]@{code=0;text=$state.jobs}
        }.GetNewClosure()
        Save = {
            param([int]$Index,$JobSnapshot,$ProcessSnapshot)
            $state.saves.Add([pscustomobject]@{index=$Index;job=$JobSnapshot;process=$ProcessSnapshot;at=$state.now})
        }.GetNewClosure()
        ClockMs = { return [long]$state.now }.GetNewClosure()
        UtcNow = { return [DateTime]::SpecifyKind([DateTime]'2026-12-04T02:00:00',[DateTimeKind]::Utc) }
        DelayMs = { param([int]$Milliseconds) $state.delays.Add($Milliseconds); $state.now += $Milliseconds }.GetNewClosure()
    }
    return @{state=$state;ports=$ports}
}
function Run-Fixture {
    param($Fixture,[int]$Duration = 30,[int]$Interval = 10,[int]$Expected = 4244,[int]$Cap = 15)
    $r = Invoke-ProbeCaptureWindow -Run 'f2_09_probe_1796350447610001' -AppUid 10208 -ExpectedPid $Expected -DurationMs $Duration -IntervalMs $Interval -MaxSamples $Cap -Ports $Fixture.ports
    Assert (($r | ConvertTo-Json -Depth 10) -notmatch 'PRIVATE_SENTINEL')
    foreach ($row in $Fixture.state.saves) { Assert (($row | ConvertTo-Json -Depth 12) -notmatch 'PRIVATE_SENTINEL') }
    return $r
}
Check 'Paired sanitized samples keep schemas separate and never infer delivery' {
    $f = Fixture; $r = Run-Fixture $f
    Assert ($r.completed -and $r.reason -eq 'window_complete' -and $r.sampleCount -eq 3 -and $r.finishedAtMs -eq 30)
    foreach ($row in $f.state.saves) {
        Assert ($row.job.schema -eq 1 -and $row.job.association -eq 'package_only')
        Assert ($row.process.fields.isFrozen -and $row.process.processStartIdentity -eq 'not_collected')
        Assert (@($row.PSObject.Properties.Name | Where-Object {$_ -in @('delivered','cause')}).Count -eq 0)
    }
}
Check 'At most fifteen samples and full window is still awaited' {
    $f = Fixture; $r = Run-Fixture $f -Duration 150000 -Interval 2000
    Assert ($r.sampleCount -eq 15 -and $r.finishedAtMs -eq 150000 -and $r.completed)
    Assert ($f.state.calls.Count -eq 45 -and $f.state.saves[-1].index -eq 14)
}
Check 'Every query receives remaining global budget without renewal' {
    $f = Fixture; $f.state.cost = 4L
    $r = Run-Fixture $f -Duration 12
    Assert ($r.completed -and $r.sampleCount -eq 1)
    Assert (($f.state.calls.budget -join ',') -eq '12,8,4')
    Assert ($f.state.calls[-1].at -lt 12)
}
Check 'Each call is capped at five seconds even with a longer window' {
    $f = Fixture; $r = Run-Fixture $f -Duration 150000 -Cap 1
    Assert ($r.completed -and @($f.state.calls | Where-Object budget -gt 5000).Count -eq 0)
}
Check 'Late query fails closed without new calls after deadline' {
    $f = Fixture; $f.state.cost = 31L
    $r = Run-Fixture $f
    Assert (!$r.completed -and $r.reason -eq 'query_timeout' -and $f.state.calls.Count -eq 1 -and $r.sampleCount -eq 0)
}
Check 'No catch-up burst after a slow but timely sample' {
    $f = Fixture; $f.state.cost = 4L
    $r = Run-Fixture $f -Duration 60 -Interval 10
    $starts = @($f.state.calls | Where-Object {$_.args[0] -eq 'get-state'})
    Assert ($r.completed -and $starts.Count -eq 3)
    Assert ($starts[1].at -eq 22 -and $starts[2].at -eq 44)
}
Check 'Changed process identity saves only unknown process fields then stops' {
    $f = Fixture; $f.state.process = Fake-Process -Number 4245
    $r = Run-Fixture $f
    Assert (!$r.completed -and $r.reason -eq 'identity_changed' -and $r.sampleCount -eq 1)
    Assert ($f.state.calls.Count -eq 2 -and $null -eq $f.state.saves[0].job)
    Assert ($f.state.saves[0].process.identityStatus -eq 'pid_changed' -and $null -eq $f.state.saves[0].process.fields.isFrozen)
}
Check 'Unknown OEM or permission result is not classified as not frozen' {
    foreach ($code in @(0,1)) {
        $f = Fixture; $f.state.process = 'OEM PRIVATE_SENTINEL'; $f.state.processCode = $code
        $r = Run-Fixture $f
        Assert ($r.completed -and $f.state.saves[0].process.status -eq 'unknown' -and $null -eq $f.state.saves[0].process.fields.isFrozen)
    }
}
Check 'Existing job-only mode does not invoke process query' {
    $f = Fixture; $r = Run-Fixture $f -Expected 0
    Assert ($r.completed -and @($f.state.calls | Where-Object {$_.args -contains 'processes'}).Count -eq 0)
    Assert ($null -eq $f.state.saves[0].process)
}
Check 'Disconnect exception invalid reply and bounded timeout are closed failures' {
    foreach ($query in @({[pscustomobject]@{code=0;text='offline'}},{throw 'PRIVATE_SENTINEL'}, {'PRIVATE_SENTINEL'}, {[pscustomobject]@{code=124;text='PRIVATE_SENTINEL'}})) {
        $f = Fixture; $f.ports.Query = $query
        $r = Run-Fixture $f
        Assert (!$r.completed -and $r.reason -in @('query_failed','query_reply_invalid','query_timeout'))
    }
}
Check 'Failed later job query still preserves sanitized process evidence' {
    $f = Fixture; $state = $f.state
    $f.ports.Query = {
        param([string[]]$Arguments,[int]$TimeoutMs)
        $state.now++
        if ($Arguments[0] -eq 'get-state') { return [pscustomobject]@{code=0;text='device'} }
        if ($Arguments -contains 'processes') { return [pscustomobject]@{code=0;text=$state.process} }
        throw 'PRIVATE_SENTINEL'
    }.GetNewClosure()
    $r = Run-Fixture $f
    Assert (!$r.completed -and $r.reason -eq 'query_failed' -and $r.sampleCount -eq 1)
    Assert ($null -eq $f.state.saves[0].job -and $f.state.saves[0].process.status -eq 'parsed')
}
Check 'Unsupported job format is preserved as unknown not empty success' {
    $f = Fixture; $f.state.jobs = 'PRIVATE_SENTINEL unknown format'
    $r = Run-Fixture $f
    Assert (!$r.completed -and $r.reason -eq 'job_format_unsupported')
    Assert (!$f.state.saves[0].job.parserSupported)
}
Check 'Only identified own job IDs are queried' {
    $f = Fixture
    $f.state.jobs = @"
Registered 1 jobs:
  JOB #u0a208/-7: abc com.example.alertafood/androidx.work.impl.background.systemjob.SystemJobService
    Source: uid=u0a208 user=0 pkg=com.example.alertafood
    Service: com.example.alertafood/androidx.work.impl.background.systemjob.SystemJobService
    Required constraints: TIMING_DELAY
    Satisfied constraints: DEVICE_NOT_DOZING
    Unsatisfied constraints: TIMING_DELAY
Pending queue:
"@
    $r = Run-Fixture $f -Duration 10
    Assert ($r.completed -and $f.state.saves[0].job.states[0].jobId -eq -7)
    Assert (@($f.state.calls | Where-Object {$_.args -contains 'get-job-state' -and $_.args[-1] -ne '-7'}).Count -eq 0)
}
Check 'Save and delay failures stop without reflecting private messages' {
    $f = Fixture; $f.ports.Save = {throw 'PRIVATE_SENTINEL'}
    $r = Run-Fixture $f
    Assert (!$r.completed -and $r.reason -eq 'save_failed')
    $f = Fixture; $f.ports.DelayMs = {throw 'PRIVATE_SENTINEL'}
    $r = Run-Fixture $f
    Assert (!$r.completed -and $r.reason -eq 'delay_failed')
}
Check 'Stalled negative backwards or failing clock does not loop indefinitely' {
    foreach ($clock in @({-1L},{throw 'PRIVATE_SENTINEL'},{'PRIVATE_SENTINEL'})) {
        $f = Fixture; $f.ports.ClockMs = $clock
        $r = Run-Fixture $f
        Assert (!$r.completed -and $r.reason -eq 'clock_invalid' -and $f.state.calls.Count -eq 0)
    }
    $f = Fixture; $f.ports.DelayMs = {}
    $r = Run-Fixture $f
    Assert (!$r.completed -and $r.reason -eq 'clock_invalid')
    $f = Fixture; $state = $f.state; $state.reads = 0
    $f.ports.ClockMs = { $state.reads++; if ($state.reads -ge 4) { return -1L }; return [long]$state.now }.GetNewClosure()
    $r = Run-Fixture $f
    Assert (!$r.completed -and $r.reason -eq 'clock_invalid')
}
Check 'Invalid UTC is not exported as arbitrary sample metadata' {
    $f = Fixture; $f.ports.UtcNow = {'PRIVATE_SENTINEL'}
    $r = Run-Fixture $f
    Assert (!$r.completed -and $r.reason -eq 'clock_invalid')
}
Check 'Invalid run missing ports and invalid bounds reject before query' {
    $f = Fixture; $f.ports.Remove('Save')
    $rejected = $false
    try { Run-Fixture $f | Out-Null } catch { $rejected = $true }
    Assert ($rejected -and $f.state.calls.Count -eq 0)
    foreach ($bad in @('PRIVATE_SENTINEL',"f2_09_probe_1796350447610001`n")) {
        $f = Fixture; $rejected = $false
        try { Invoke-ProbeCaptureWindow -Run $bad -AppUid 10208 -Ports $f.ports | Out-Null } catch { $rejected = $true }
        Assert ($rejected -and $f.state.calls.Count -eq 0)
    }
}
# Real capture adapters extracted by AST, with IO/process functions replaced BEFORE use.
$tokens = $null; $errors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'Capture-JobSnapshot.ps1'),[ref]$tokens,[ref]$errors)
Assert ($errors.Count -eq 0)
foreach ($definition in $ast.FindAll({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst]},$false)) { . ([scriptblock]::Create($definition.Extent.Text)) }
$assignment = @($ast.FindAll({param($n) $n -is [Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$capturePorts'},$false))[0]
. ([scriptblock]::Create($assignment.Extent.Text))
$script:savedNames = [Collections.Generic.List[string]]::new()
function Write-ProbeCaptureJson {param([string]$Name,$Value) $script:savedNames.Add($Name)}
Check 'Capture save adapter keeps process files separate and forwards partial samples' {
    $script:savedNames.Clear()
    & $capturePorts.Save -Index 0 -JobSnapshot ([pscustomobject]@{schema=1}) -ProcessSnapshot ([pscustomobject]@{schema=1})
    Assert (($script:savedNames -join ',') -eq 'snapshot-0000.json,process-0000.json')
    $script:savedNames.Clear()
    & $capturePorts.Save -Index 1 -JobSnapshot $null -ProcessSnapshot ([pscustomobject]@{schema=1})
    Assert (($script:savedNames -join ',') -eq 'process-0001.json')
}
Check 'Capture query adapter forwards exact remaining budget to bounded helper' {
    function Read-ProbeAdb {
        param([string[]]$Arguments,[int]$TimeoutMs)
        Assert ($TimeoutMs -eq 17 -and $Arguments[-1] -eq 'com.example.alertafood')
        return [pscustomobject]@{exitCode=0;text='SYNTHETIC'}
    }
    $r = & $capturePorts.Query -Arguments @('shell','dumpsys','activity','processes','com.example.alertafood') -TimeoutMs 17
    Assert ($r.code -eq 0 -and $r.text -eq 'SYNTHETIC')
}
Write-Output "PROBE_CAPTURE_TESTS_PASSED=$script:passed; fake queries/clocks/saves only, no ADB."
