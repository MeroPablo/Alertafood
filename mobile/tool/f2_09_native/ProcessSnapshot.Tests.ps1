# Offline only: synthetic strings and injected ports, no ADB or files created.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Import-Module (Join-Path $PSScriptRoot 'ProcessSnapshot.psm1') -Force
$script:passed = 0
function Assert { param([bool]$Value) if (!$Value) { throw 'Process snapshot assertion failed' } }
function Check { param([string]$Name, [scriptblock]$Body) & $Body; $script:passed++; Write-Output "PASS $Name" }
function Own-Record {
    param([int]$Number = 4244, [string]$Uid = '10208', [string]$Token = 'u0a208',
          [string]$Name = 'com.example.alertafood')
    return @"
  *APP* UID $Uid ProcessRecord{a1b2 ${Number}:$Name/$Token}
    user #0 uid=$Uid gids={3003, 9997}
    packageList={com.example.alertafood}
    pid=$Number
    curProcState=19 mRepProcState=19 setProcState=19 lastStateTime=-12s345ms
    cached=true empty=true
    hasPendingCompaction=false    isFreezeExempt=false isPendingFreeze=false isFrozen=true
    PRIVATE_SENTINEL=not_exported
"@
}
function Wrap-Dump {
    param([string]$Body)
    return "ACTIVITY MANAGER RUNNING PROCESSES (dumpsys activity processes)`n  All known processes:`n$Body`n  Process LRU list:`n"
}
function Parse { param([string]$Text) return ConvertFrom-ProbeProcessDump -Dump $Text -AppUid 10208 -ExpectedPid 4244 }
function Unknown-Fields {
    param($Result)
    foreach ($key in @('isFrozen','isPendingFreeze','isFreezeExempt','cached','curProcState','setProcState')) {
        Assert ($null -eq $Result.fields.$key -and $Result.fieldStatus.$key -eq 'unknown')
    }
}
function Private-Check {
    param($Result)
    $json = $Result | ConvertTo-Json -Depth 8
    Assert ($json -notmatch 'PRIVATE_SENTINEL|another.private|untrustedError|SECRET_FOOD')
    Assert (@($Result.PSObject.Properties.Name | Where-Object { $_ -in @('cause','delivered','backgroundVerified','dump','raw','message') }).Count -eq 0)
}
$own = Own-Record
Check 'Parses explicitly frozen own process with closed typed fields' {
    $r = Parse (Wrap-Dump $own)
    Assert ($r.schema -eq 1 -and $r.status -eq 'parsed' -and $r.reason -eq 'parsed')
    Assert ($r.identityStatus -eq 'matched_pid_uid' -and $r.observedPid -eq 4244)
    Assert ($r.fields.isFrozen -is [bool] -and $r.fields.isFrozen)
    Assert (!$r.fields.isPendingFreeze -and !$r.fields.isFreezeExempt -and $r.fields.cached)
    Assert ($r.fields.curProcState -eq 19 -and $r.fields.setProcState -eq 19)
    Assert ($r.processStartIdentity -eq 'not_collected')
    Private-Check $r
}
Check 'Explicit false is observed false and not an unknown default' {
    $r = Parse (Wrap-Dump ($own -replace 'isFrozen=true','isFrozen=false'))
    Assert ($r.fields.isFrozen -is [bool] -and !$r.fields.isFrozen -and $r.fieldStatus.isFrozen -eq 'observed')
}
Check 'Pending or cached true is not promoted to frozen' {
    $r = Parse (Wrap-Dump ($own -replace 'isPendingFreeze=false isFrozen=true','isPendingFreeze=true isFrozen=false'))
    Assert ($r.fields.isPendingFreeze -and $r.fields.cached -and !$r.fields.isFrozen)
}
Check 'Missing frozen field remains unknown while other fields stay independent' {
    $r = Parse (Wrap-Dump ($own -replace ' isFrozen=true',''))
    Assert ($null -eq $r.fields.isFrozen -and $r.fieldStatus.isFrozen -eq 'unknown' -and $r.status -eq 'partial')
    Assert ($r.fieldStatus.isPendingFreeze -eq 'observed')
}
Check 'Absent optimizer line does not produce false freezer values' {
    $r = Parse (Wrap-Dump ($own -replace '(?m)^    hasPendingCompaction=[^\r\n]*',''))
    Assert ($null -eq $r.fields.isFrozen -and $r.fieldStatus.isFrozen -eq 'unknown')
    Assert ($r.fieldStatus.cached -eq 'observed' -and $r.status -eq 'partial')
}
Check 'Duplicate or invalid optimizer tokens invalidate that group' {
    foreach ($suffix in @(' isFrozen=false',' PRIVATE_SENTINEL=1')) {
        $r = Parse (Wrap-Dump ($own -replace 'isFrozen=true',("isFrozen=true$suffix")))
        Assert ($null -eq $r.fields.isFrozen -and $null -eq $r.fields.isPendingFreeze)
        Private-Check $r
    }
    $r = Parse (Wrap-Dump ($own -replace 'isFrozen=true','isFrozen=True'))
    Assert ($null -eq $r.fields.isFrozen)
}
Check 'Duplicate optimizer lines and loose duplicate fields are not accepted' {
    foreach ($extra in @('    hasPendingCompaction=false isFrozen=false','    isFrozen=false','    isFrozen =false','    ISFROZEN=false','    hasPendingCompaction =false isFrozen=false')) {
        $r = Parse (Wrap-Dump ("$own`n$extra"))
        Assert ($null -eq $r.fields.isFrozen)
    }
}
Check 'Nested fields and arbitrary text cannot become observations' {
    $body = $own -replace '(?m)^    hasPendingCompaction=[^\r\n]*',''
    $body += "`n        hasPendingCompaction=false isFrozen=true`n    extras=PRIVATE_SENTINEL isFrozen=true"
    $r = Parse (Wrap-Dump $body)
    Assert ($null -eq $r.fields.isFrozen)
    Private-Check $r
}
Check 'Unknown booleans and numeric states are not coerced' {
    foreach ($replacement in @('isFrozen=1','isFrozen=SECRET_FOOD','isFrozen=false trailing')) {
        $r = Parse (Wrap-Dump ($own -replace 'isFrozen=true',$replacement))
        Assert ($null -eq $r.fields.isFrozen)
        Private-Check $r
    }
    foreach ($replacement in @('curProcState=99','curProcState=-1','curProcState=2extra')) {
        $r = Parse (Wrap-Dump ($own -replace 'curProcState=19',$replacement))
        Assert ($null -eq $r.fields.curProcState -and $null -eq $r.fields.setProcState)
    }
}
Check 'Duplicate cached or process-state lines stay unknown' {
    foreach ($extra in @('    cached=false empty=false','    cached =false empty=false','    CACHED=false empty=false','    curProcState=2 mRepProcState=2 setProcState=2 lastStateTime=0','    curProcState =2')) {
        $r = Parse (Wrap-Dump ("$own`n$extra"))
        $key = if ($extra -match '^    cached') { 'cached' } else { 'curProcState' }
        Assert ($null -eq $r.fields.$key)
    }
}
Check 'Line endings and source duration variants are supported' {
    foreach ($duration in @('0','--','-1d2h3m4s5ms','+3ms')) {
        $dump = (Wrap-Dump ($own -replace '-12s345ms',$duration)).Replace("`n","`r`n")
        $r = Parse $dump
        Assert ($r.status -eq 'parsed')
    }
}
Check 'Numeric UID token is accepted only with matching redundant identity' {
    $r = Parse (Wrap-Dump (Own-Record -Token '10208'))
    Assert ($r.status -eq 'parsed')
}
Check 'Foreign package prefix suffix and secondary process do not match main process' {
    foreach ($name in @('com.example.alertafood.extra','prefix.com.example.alertafood','com.example.alertafood:worker','another.private')) {
        $r = Parse (Wrap-Dump (Own-Record -Name $name))
        Assert ($r.reason -eq 'record_missing_or_unrecognized' -and $null -eq $r.observedPid)
        Unknown-Fields $r; Private-Check $r
    }
}
Check 'Wrong header UID or other Android user is not exported' {
    foreach ($record in @((Own-Record -Uid '10209' -Token 'u0a209'),(Own-Record -Uid '110208' -Token 'u1a208'))) {
        $r = Parse (Wrap-Dump $record)
        Assert ($r.identityStatus -eq 'unknown' -and $null -eq $r.observedPid)
        Unknown-Fields $r
    }
}
Check 'Mismatching inner UID token user body PID or package is rejected' {
    foreach ($record in @(
        (Own-Record -Token 'u1a208'),
        ($own -replace 'user #0','user #1'),
        ($own -replace 'uid=10208','uid=10209'),
        ($own -replace '    pid=4244','    pid=4245'),
        ($own -replace 'packageList=\{com.example.alertafood\}','packageList={another.private}'),
        ($own -replace 'packageList=\{com.example.alertafood\}','packageList={com.example.alertafood, another.private}')
    )) {
        $r = Parse (Wrap-Dump $record)
        Assert ($r.reason -eq 'identity_unverified' -and $null -eq $r.observedPid)
        Unknown-Fields $r; Private-Check $r
    }
}
Check 'Missing duplicate or isolated identity body cannot borrow field values' {
    foreach ($body in @(
        ($own -replace '(?m)^    pid=[^\r\n]*',''),
        ("$own`n    pid=4244"),
        ("$own`n    pid =4244"),
        ("$own`n    PID=4244"),
        ("$own`n    packageList={com.example.alertafood}"),
        ("$own`n    packageList ={com.example.alertafood}"),
        ($own -replace ' gids=',' ISOLATED uid=99001 gids=')
    )) {
        $r = Parse (Wrap-Dump $body)
        Assert ($r.reason -eq 'identity_unverified'); Unknown-Fields $r
    }
}
Check 'Changed own PID is explicit and fields are not attached to old identity' {
    $r = Parse (Wrap-Dump (Own-Record -Number 4245))
    Assert ($r.identityStatus -eq 'pid_changed' -and $r.reason -eq 'pid_changed' -and $r.observedPid -eq 4245)
    Assert ($r.expectedPid -eq 4244 -and $r.processStartIdentity -eq 'not_collected')
    Unknown-Fields $r
}
Check 'Duplicate own records or two own PIDs are ambiguous' {
    foreach ($extra in @($own,(Own-Record -Number 4245))) {
        $r = Parse (Wrap-Dump ("$own`n$extra"))
        Assert ($r.reason -eq 'identity_ambiguous' -and $null -eq $r.observedPid)
        Unknown-Fields $r
    }
}
Check 'Foreign blocks do not contaminate own records or output' {
    $foreign = (Own-Record -Name 'another.private' -Uid '10209' -Token 'u0a209') -replace 'isFrozen=true','isFrozen=false'
    $r = Parse (Wrap-Dump ("$foreign`n$own`n$foreign"))
    Assert ($r.status -eq 'parsed' -and $r.fields.isFrozen)
    Private-Check $r
}
Check 'Unrecognized or absent sections are unknown never process absent' {
    foreach ($text in @('', 'Permission Denial PRIVATE_SENTINEL', ("history`n$own"), ("ACTIVITY MANAGER RUNNING PROCESSES (dumpsys activity processes)`n$own"), (Wrap-Dump ''))) {
        $r = Parse $text
        Assert ($r.status -eq 'unknown' -and $null -eq $r.observedPid)
        Unknown-Fields $r; Private-Check $r
    }
}
Check 'History freezer list and LRU entries cannot supply a matching process' {
    $text = (Wrap-Dump '  End:') + "`n$own`n  Apps frozen: 1`n    4000: 4244 com.example.alertafood"
    $r = Parse $text
    Assert ($r.reason -eq 'record_missing_or_unrecognized'); Unknown-Fields $r
}
Check 'Malformed headers duplicate sections and overflowing PID fail closed' {
    foreach ($text in @(
        (Wrap-Dump ($own -replace 'ProcessRecord\{','OEMRecord{')),
        (Wrap-Dump ($own -replace '4244:','9999999999:')),
        ((Wrap-Dump $own) + "`n  All known processes:`n$own"),
        ((Wrap-Dump $own) + "`nACTIVITY MANAGER RUNNING PROCESSES (dumpsys activity processes)")
    )) {
        $r = Parse $text
        Assert ($r.status -eq 'unknown'); Unknown-Fields $r
    }
}
Check 'Failed query is unknown and ignores even apparently valid dump' {
    foreach ($code in @(1,124,125)) {
        $r = ConvertFrom-ProbeProcessDump -Dump (Wrap-Dump $own) -AppUid 10208 -ExpectedPid 4244 -ExitCode $code
        Assert ($r.reason -eq 'query_failed'); Unknown-Fields $r
    }
}
Check 'Input text line and per-record bounds are enforced without echoing input' {
    foreach ($text in @(('x' * 2097153), (Wrap-Dump ($own + "`n" + ('x' * 4097))), (Wrap-Dump ($own + ("`n    extra" * 513))), ("`n" * 20001))) {
        $r = Parse $text
        Assert ($r.reason -eq 'input_limit'); Unknown-Fields $r
    }
}
Check 'More than 512 process headers are rejected' {
    $foreign = Own-Record -Name 'another.private' -Uid '10209' -Token 'u0a209'
    $r = Parse (Wrap-Dump (($foreign + "`n") * 513))
    Assert ($r.reason -eq 'input_limit'); Unknown-Fields $r; Private-Check $r
}
Check 'Invalid expected identities are rejected before parsing' {
    foreach ($uidValue in @(0,9999,100000,110208)) {
        $rejected = $false
        try { ConvertFrom-ProbeProcessDump -Dump '' -AppUid $uidValue -ExpectedPid 4244 | Out-Null } catch { $rejected = $true }
        Assert $rejected
    }
    $rejected = $false
    try { ConvertFrom-ProbeProcessDump -Dump '' -AppUid 10208 -ExpectedPid 0 | Out-Null } catch { $rejected = $true }
    Assert $rejected
}
function Adapter-Fixture {
    $state = @{ clock = [Collections.Generic.Queue[long]]::new(); calls = 0; response = [pscustomobject]@{ code = 0; text = (Wrap-Dump (Own-Record)) } }
    $state.clock.Enqueue(100); $state.clock.Enqueue(150)
    $query = {
        param([string[]]$Arguments, [int]$TimeoutMs)
        $state.calls++
        Assert (($Arguments -join ' ') -ceq 'shell dumpsys activity processes com.example.alertafood')
        Assert ($TimeoutMs -eq 5000)
        return $state.response
    }.GetNewClosure()
    $clock = { return [long]$state.clock.Dequeue() }.GetNewClosure()
    $utc = { return [DateTime]::SpecifyKind([DateTime]'2026-12-04T02:00:00', [DateTimeKind]::Utc) }
    return @{ state = $state; query = $query; clock = $clock; utc = $utc }
}
function Read-Fixture {
    param($Fixture)
    return Get-ProbeProcessSnapshot -AppUid 10208 -ExpectedPid 4244 -QueryPort $Fixture.query -ClockMs $Fixture.clock -UtcNow $Fixture.utc
}
Check 'Injected query adapter forwards exact read-only command and timing' {
    $f = Adapter-Fixture; $r = Read-Fixture $f
    Assert ($f.state.calls -eq 1 -and $r.status -eq 'parsed')
    Assert ($r.queryTiming.hostBeforeMs -eq 100 -and $r.queryTiming.hostAfterMs -eq 150)
    Assert ($r.queryTiming.hostBeforeUtc -match 'Z$' -and $r.queryTiming.budgetMs -eq 5000)
    Private-Check $r
}
Check 'Adapter rejects query errors invalid replies and arbitrary private fields' {
    foreach ($reply in @($null,'PRIVATE_SENTINEL',@($true,$false),([pscustomobject]@{ code = '0'; text = 'PRIVATE_SENTINEL' }),([pscustomobject]@{ code = 0; text = $null }))) {
        $f = Adapter-Fixture; $f.state.response = $reply
        $r = Read-Fixture $f
        Assert ($r.reason -eq 'query_reply_invalid'); Unknown-Fields $r; Private-Check $r
    }
    $f = Adapter-Fixture; $f.query = { throw 'untrustedError PRIVATE_SENTINEL' }
    $r = Read-Fixture $f
    Assert ($r.reason -eq 'query_failed'); Unknown-Fields $r; Private-Check $r
    $f = Adapter-Fixture; $f.state.response = [pscustomobject]@{code=1; text='PRIVATE_SENTINEL'; failureCode='untrustedError'}
    $r = Read-Fixture $f
    Assert ($r.reason -eq 'query_failed'); Unknown-Fields $r; Private-Check $r
}
Check 'Late reply is rejected instead of labelling old data observed' {
    $f = Adapter-Fixture; $f.state.clock.Clear(); $f.state.clock.Enqueue(100); $f.state.clock.Enqueue(5101)
    $r = Read-Fixture $f
    Assert ($r.reason -eq 'query_timeout' -and $r.queryTiming.hostAfterMs -eq 5101)
    Unknown-Fields $r
}
Check 'Invalid initial clocks prevent querying or exporting arbitrary clock text' {
    foreach ($clock in @({-1L},{'PRIVATE_SENTINEL'},{$null},{1;2})) {
        $f = Adapter-Fixture; $f.clock = $clock
        $r = Read-Fixture $f
        Assert ($r.reason -eq 'clock_invalid' -and $f.state.calls -eq 0)
        Unknown-Fields $r; Private-Check $r
    }
    $f = Adapter-Fixture; $f.utc = {'PRIVATE_SENTINEL'}
    $r = Read-Fixture $f
    Assert ($r.reason -eq 'clock_invalid' -and $f.state.calls -eq 0); Private-Check $r
}
Check 'Backwards or failed final clock prevents attaching process fields' {
    $f = Adapter-Fixture; $f.state.clock.Clear(); $f.state.clock.Enqueue(100); $f.state.clock.Enqueue(99)
    $r = Read-Fixture $f
    Assert ($r.reason -eq 'clock_invalid' -and $null -eq $r.queryTiming.hostAfterMs); Unknown-Fields $r
    $f = Adapter-Fixture; $f.state.clock.Clear(); $f.state.clock.Enqueue(100)
    $r = Read-Fixture $f
    Assert ($r.reason -eq 'clock_invalid'); Unknown-Fields $r
}
Check 'Module has no executable file IO ADB launcher or device mutations' {
    $tokens = $null; $errors = $null
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'ProcessSnapshot.psm1'), [ref]$tokens, [ref]$errors)
    Assert ($errors.Count -eq 0)
    $allowed = @('Set-StrictMode','New-ProbeProcessResult','Set-ProbeObservedField','Read-ProbeProcessFields','ConvertFrom-ProbeProcessDump','Where-Object','Select-Object','Add-Member','Export-ModuleMember')
    foreach ($command in $ast.FindAll({param($node) $node -is [Management.Automation.Language.CommandAst]},$true)) {
        $name = $command.GetCommandName()
        if ($null -ne $name) { Assert ($name -in $allowed) }
    }
}
Write-Output "PROCESS_SNAPSHOT_TESTS_PASSED=$script:passed; synthetic dumps/injected query only, no ADB."
