Set-StrictMode -Version Latest

function New-ProbeProcessResult {
    param([int]$AppUid, [int]$ExpectedPid)
    $fields = [ordered]@{}; $states = [ordered]@{}
    foreach ($key in @('isFrozen', 'isPendingFreeze', 'isFreezeExempt', 'cached', 'curProcState', 'setProcState')) {
        $fields[$key] = $null; $states[$key] = 'unknown'
    }
    return [pscustomobject]@{ schema = 1; package = 'com.example.alertafood';
        uid = $AppUid; expectedPid = $ExpectedPid; observedPid = $null;
        identityStatus = 'unknown'; processStartIdentity = 'not_collected';
        status = 'unknown'; reason = 'format_unrecognized';
        fields = [pscustomobject]$fields; fieldStatus = [pscustomobject]$states }
}

function Set-ProbeObservedField {
    param($Result, [string]$Name, $Value)
    $Result.fields.$Name = $Value
    $Result.fieldStatus.$Name = 'observed'
}

function Read-ProbeProcessFields {
    param($Result, [string[]]$Lines)
    # Read only source-owned top-level lines, never fields embedded in extras/nested dumps.
    $optimizer = @($Lines | Where-Object { $_ -match '^    hasPendingCompaction(?:\s|=|$)' })
    $looseOptimizer = @($Lines | Where-Object { $_ -match '^    (isFrozen|isPendingFreeze|isFreezeExempt)(?:\s|=|$)' })
    if ($optimizer.Count -eq 1 -and $looseOptimizer.Count -eq 0) {
        $tokens = @($optimizer[0].Trim() -split ' +')
        $values = @{}; $valid = $true
        foreach ($token in $tokens) {
            if ($token -cnotmatch '^(hasPendingCompaction|isFreezeExempt|isPendingFreeze|isFrozen)=(true|false)$') { $valid = $false; break }
            $key = $Matches[1]; $value = $Matches[2] -ceq 'true'
            if ($values.ContainsKey($key)) { $valid = $false; break }
            $values[$key] = $value
        }
        if ($valid) {
            foreach ($key in @('isFreezeExempt', 'isPendingFreeze', 'isFrozen')) {
                if ($values.ContainsKey($key)) { Set-ProbeObservedField $Result $key $values[$key] }
            }
        }
    }
    $cached = @($Lines | Where-Object { $_ -match '^    cached(?:\s|=|$)' })
    if ($cached.Count -eq 1 -and $cached[0] -cmatch '^    cached=(true|false) empty=(true|false)$') {
        Set-ProbeObservedField $Result 'cached' ($Matches[1] -ceq 'true')
    }
    $processState = @($Lines | Where-Object { $_ -match '^    curProcState(?:\s|=|$)' })
    $duration = '(?:[+-]?(?:[0-9]{1,9}(?:ms|d|h|m|s)){1,5}|0|--)'
    if ($processState.Count -eq 1 -and $processState[0] -cmatch ("^    curProcState=([0-9]{1,2}) mRepProcState=([0-9]{1,2}) setProcState=([0-9]{1,2}) lastStateTime=$duration`$")) {
        $currentState = [int]$Matches[1]; $reportedState = [int]$Matches[2]; $setState = [int]$Matches[3]
        # AOSP API33 process state range. An unknown version is not silently relabelled.
        if ($currentState -le 20 -and $reportedState -le 20 -and $setState -le 20) {
            Set-ProbeObservedField $Result 'curProcState' $currentState
            Set-ProbeObservedField $Result 'setProcState' $setState
        }
    }
    $known = @($Result.fieldStatus.PSObject.Properties | Where-Object Value -eq 'observed').Count
    $Result.status = if ($known -eq 6) { 'parsed' } elseif ($known -gt 0) { 'partial' } else { 'unknown' }
    $Result.reason = if ($known -eq 6) { 'parsed' } else { 'fields_missing_or_unrecognized' }
}

function ConvertFrom-ProbeProcessDump {
    param([Parameter(Mandatory)][AllowEmptyString()][string]$Dump,
          [Parameter(Mandatory)][ValidateRange(10000, 99999)][int]$AppUid,
          [Parameter(Mandatory)][ValidateRange(1, 2147483647)][int]$ExpectedPid,
          [int]$ExitCode = 0)
    $result = New-ProbeProcessResult $AppUid $ExpectedPid
    if ($ExitCode -ne 0) { $result.reason = 'query_failed'; return $result }
    if ($Dump.Length -gt 2097152) { $result.reason = 'input_limit'; return $result }
    $lines = @($Dump -split '\r?\n')
    if ($lines.Count -gt 20000 -or @($lines | Where-Object Length -gt 4096).Count -gt 0) { $result.reason = 'input_limit'; return $result }
    $headers = @($lines | Where-Object { $_ -ceq 'ACTIVITY MANAGER RUNNING PROCESSES (dumpsys activity processes)' })
    if ($headers.Count -ne 1 -or ($lines | Where-Object { $_.Trim().Length -gt 0 } | Select-Object -First 1) -cne $headers[0]) { return $result }
    $sections = @(); for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -ceq '  All known processes:') { $sections += $i } }
    if ($sections.Count -ne 1) { $result.reason = 'process_section_unrecognized'; return $result }
    $own = [Collections.Generic.List[object]]::new()
    $current = $null; $records = 0
    $headerPattern = '^  \*(?:APP|PERS)\* UID ([0-9]{1,6}) ProcessRecord\{[0-9a-f]{1,16} ([1-9][0-9]{0,9}):([A-Za-z0-9_.:]+)/(u[0-9]+[ai][0-9]+|[0-9]+)\}$'
    for ($i = $sections[0] + 1; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        if ($line.Trim().Length -eq 0) { continue }
        if ($line.StartsWith('  *')) {
            if ($line -cnotmatch $headerPattern) { return $result }
            if (++$records -gt 512) { $result.reason = 'input_limit'; return $result }
            $recordUid = [int]$Matches[1]; $processNumber = 0
            if (![int]::TryParse($Matches[2], [ref]$processNumber)) { return $result }
            $processName = $Matches[3]; $uidToken = $Matches[4]
            $current = $null
            if ($recordUid -eq $AppUid -and $processName -ceq 'com.example.alertafood') {
                $current = @{ number = $processNumber; token = $uidToken; lines = [Collections.Generic.List[string]]::new() }
                $own.Add($current)
            }
        } elseif ($line.StartsWith('    ')) {
            if ($null -ne $current) {
                if ($current.lines.Count -ge 512) { $result.reason = 'input_limit'; return $result }
                $current.lines.Add($line)
            }
        } else { break } # Do not parse history, LRU lists, Apps frozen or other sections.
    }
    if ($own.Count -eq 0) { $result.reason = 'record_missing_or_unrecognized'; return $result }
    if ($own.Count -ne 1) { $result.reason = 'identity_ambiguous'; return $result }
    $record = $own[0]
    $uidToken = 'u0a' + ($AppUid - 10000)
    $users = @($record.lines | Where-Object { $_ -match '^    user #' })
    $packages = @($record.lines | Where-Object { $_ -match '^    packageList(?:\s|=|$)' })
    $numbers = @($record.lines | Where-Object { $_ -match '^    pid(?:\s|=|$)' })
    $userPattern = '^    user #0 uid=' + $AppUid + ' gids=\{(?:[0-9]+(?:, [0-9]+)*)?\}$'
    if ($record.token -cnotin @($uidToken, "$AppUid") -or
        $users.Count -ne 1 -or $users[0] -cnotmatch $userPattern -or
        $packages.Count -ne 1 -or $packages[0] -cne '    packageList={com.example.alertafood}' -or
        $numbers.Count -ne 1 -or $numbers[0] -cne ('    pid=' + $record.number)) {
        $result.reason = 'identity_unverified'; return $result
    }
    $result.observedPid = $record.number
    if ($record.number -ne $ExpectedPid) {
        $result.identityStatus = 'pid_changed'; $result.reason = 'pid_changed'; return $result
    }
    $result.identityStatus = 'matched_pid_uid'
    Read-ProbeProcessFields -Result $result -Lines $record.lines.ToArray()
    return $result
}

# Offline-capable query adapter only. No process/ADB launcher or file writes here.
# The caller must supply a bounded query port; this function cannot interrupt a scriptblock.
function Get-ProbeProcessSnapshot {
    param([Parameter(Mandatory)][ValidateRange(10000, 99999)][int]$AppUid,
          [Parameter(Mandatory)][ValidateRange(1, 2147483647)][int]$ExpectedPid,
          [Parameter(Mandatory)][scriptblock]$QueryPort,
          [Parameter(Mandatory)][scriptblock]$ClockMs,
          [Parameter(Mandatory)][scriptblock]$UtcNow,
          [ValidateRange(1, 30000)][int]$TimeoutMs = 5000)
    $result = New-ProbeProcessResult $AppUid $ExpectedPid
    $timing = [pscustomobject]@{ hostBeforeMs = $null; hostAfterMs = $null;
        hostBeforeUtc = $null; hostAfterUtc = $null; budgetMs = $TimeoutMs }
    $result | Add-Member -NotePropertyName queryTiming -NotePropertyValue $timing
    try {
        $before = & $ClockMs; $utcBefore = & $UtcNow
        if (($before -isnot [int] -and $before -isnot [long]) -or $before -lt 0 -or
            $utcBefore -isnot [DateTime] -or $utcBefore.Kind -ne [DateTimeKind]::Utc) { throw 'clock_invalid' }
        $timing.hostBeforeMs = [long]$before; $timing.hostBeforeUtc = $utcBefore.ToString('o')
    } catch { $result.reason = 'clock_invalid'; return $result }
    $reply = $null; $failed = $false
    try {
        $reply = & $QueryPort -Arguments @('shell', 'dumpsys', 'activity', 'processes', 'com.example.alertafood') -TimeoutMs $TimeoutMs
    } catch { $failed = $true }
    try {
        $after = & $ClockMs; $utcAfter = & $UtcNow
        if (($after -isnot [int] -and $after -isnot [long]) -or $after -lt $before -or
            $utcAfter -isnot [DateTime] -or $utcAfter.Kind -ne [DateTimeKind]::Utc) { throw 'clock_invalid' }
        $timing.hostAfterMs = [long]$after; $timing.hostAfterUtc = $utcAfter.ToString('o')
    } catch { $result.reason = 'clock_invalid'; return $result }
    if ($after - $before -gt $TimeoutMs) { $result.reason = 'query_timeout'; return $result }
    if ($failed) { $result.reason = 'query_failed'; return $result }
    if ($null -eq $reply -or $reply -is [array] -or
        !$reply.PSObject.Properties['code'] -or $reply.code -isnot [int] -or
        !$reply.PSObject.Properties['text'] -or $reply.text -isnot [string]) {
        $result.reason = 'query_reply_invalid'; return $result
    }
    $parsed = ConvertFrom-ProbeProcessDump -Dump $reply.text -AppUid $AppUid -ExpectedPid $ExpectedPid -ExitCode $reply.code
    $parsed | Add-Member -NotePropertyName queryTiming -NotePropertyValue $timing
    return $parsed
}

Export-ModuleMember -Function ConvertFrom-ProbeProcessDump, Get-ProbeProcessSnapshot
