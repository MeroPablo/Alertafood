Set-StrictMode -Version Latest
Import-Module (Join-Path $PSScriptRoot 'JobSnapshot.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'ProcessSnapshot.psm1') -Force

# Injected ports only. Actual process bounds belong to BoundedProcess at the boundary.
function Invoke-ProbeCaptureWindow {
    param([Parameter(Mandatory)][string]$Run,
          [Parameter(Mandatory)][ValidateRange(10000,99999)][int]$AppUid,
          [ValidateRange(0,2147483647)][int]$ExpectedPid = 0,
          [ValidateRange(1,240000)][int]$DurationMs = 150000,
          [ValidateRange(1,30000)][int]$IntervalMs = 10000,
          [ValidateRange(1,15)][int]$MaxSamples = 15,
          [Parameter(Mandatory)][hashtable]$Ports)
    if ($Run -cnotmatch '\Af2_09_probe_[1-9][0-9]{12,19}\z') { throw [ArgumentException]::new('capture_run_invalid') }
    foreach ($key in @('Query','Save','ClockMs','UtcNow','DelayMs')) {
        if (!$Ports.ContainsKey($key) -or $Ports[$key] -isnot [scriptblock]) { throw [ArgumentException]::new('capture_port_invalid') }
    }
    $state = @{ last = 0L; deadline = 0L; failure = $null }
    $clockPort = $Ports.ClockMs; $queryPort = $Ports.Query
    $readClock = {
        try {
            $value = & $clockPort
            if (($value -isnot [int] -and $value -isnot [long]) -or $value -lt $state.last) { throw 'invalid' }
            $state.last = [long]$value
            return [long]$value
        } catch { $state.failure = 'clock_invalid'; throw [InvalidOperationException]::new('capture_clock_invalid') }
    }.GetNewClosure()
    $query = {
        param([string[]]$Arguments, [int]$TimeoutMs = 5000)
        $now = & $readClock
        $remaining = $state.deadline - $now
        if ($remaining -le 0) { $state.failure = 'query_timeout'; throw [TimeoutException]::new('capture_budget_expired') }
        $budget = [int][Math]::Min(5000, [Math]::Min($TimeoutMs, $remaining))
        try { $reply = & $queryPort -Arguments $Arguments -TimeoutMs $budget }
        catch { $state.failure = 'query_failed'; throw [InvalidOperationException]::new('capture_query_failed') }
        $after = & $readClock
        if ($after -gt $state.deadline -or $after - $now -gt $budget) {
            $state.failure = 'query_timeout'; throw [TimeoutException]::new('capture_query_late')
        }
        if ($null -eq $reply -or $reply -is [array] -or !$reply.PSObject.Properties['code'] -or
            $reply.code -isnot [int] -or !$reply.PSObject.Properties['text'] -or $reply.text -isnot [string]) {
            $state.failure = 'query_reply_invalid'; throw [InvalidOperationException]::new('capture_query_reply_invalid')
        }
        if ($reply.code -eq 124) { $state.failure = 'query_timeout'; throw [TimeoutException]::new('capture_query_timeout') }
        return [pscustomobject]@{ code = $reply.code; text = $reply.text }
    }.GetNewClosure()
    $count = 0; $start = $null; $finished = $null
    try {
        $start = & $readClock
        if ($start -gt [long]::MaxValue - $DurationMs) { $state.failure = 'clock_invalid'; throw 'capture_clock_invalid' }
        $state.deadline = $start + $DurationMs
        while ((& $readClock) -lt $state.deadline) {
            if ($count -ge $MaxSamples) {
                $before = & $readClock
                $remaining = $state.deadline - $before
                if ($remaining -le 0) { break }
                try { & $Ports.DelayMs ([int]$remaining) | Out-Null } catch { $state.failure = 'delay_failed'; throw 'capture_delay_failed' }
                if ((& $readClock) -le $before) { $state.failure = 'clock_invalid'; throw 'capture_clock_stalled' }
                continue
            }
            $process = $null; $snapshot = $null
            try {
                $connected = & $query -Arguments @('get-state')
                if ($connected.code -ne 0 -or $connected.text.Trim() -cne 'device') { $state.failure = 'query_failed'; throw 'capture_connection_failed' }
                if ($ExpectedPid -gt 0) {
                    $budget = [int][Math]::Min(5000, $state.deadline - (& $readClock))
                    if ($budget -le 0) { $state.failure = 'query_timeout'; throw 'capture_budget_expired' }
                    $process = Get-ProbeProcessSnapshot -AppUid $AppUid -ExpectedPid $ExpectedPid -QueryPort $query -ClockMs $readClock -UtcNow $Ports.UtcNow -TimeoutMs $budget
                    if ($process.reason -eq 'clock_invalid') { $state.failure = 'clock_invalid'; throw 'capture_clock_invalid' }
                    if ($null -ne $state.failure) { throw 'capture_query_failed' }
                    if ($process.identityStatus -eq 'pid_changed') { $state.failure = 'identity_changed'; throw 'capture_identity_changed' }
                }
                $dump = & $query -Arguments @('shell','dumpsys','jobscheduler')
                if ($dump.code -ne 0) { $state.failure = 'query_failed'; throw 'capture_job_query_failed' }
                $parsed = ConvertFrom-ProbeJobDump -Dump $dump.text -AppUid $AppUid
                if ($parsed.jobs.Count -gt 32) { $state.failure = 'job_limit'; throw 'capture_job_limit' }
                $utc = & $Ports.UtcNow
                if ($utc -isnot [DateTime] -or $utc.Kind -ne [DateTimeKind]::Utc) { $state.failure = 'clock_invalid'; throw 'capture_utc_invalid' }
                $snapshot = [pscustomobject]@{ schema = 1; runLabel = $Run; association = 'package_only';
                    hostUtc = $utc.ToString('o'); elapsedSeconds = [int](((& $readClock) - $start) / 1000);
                    uid = $AppUid; parserSupported = $parsed.supported; parserReason = $parsed.reason;
                    jobs = @($parsed.jobs); states = @() }
                $queries = [Collections.Generic.List[object]]::new()
                foreach ($job in $parsed.jobs) {
                    $reply = & $query -Arguments @('shell','cmd','jobscheduler','get-job-state','-u','0','com.example.alertafood',"$($job.jobId)")
                    $queries.Add([pscustomobject]@{ jobId = $job.jobId; state = (ConvertFrom-ProbeJobState -Text $reply.text -ExitCode $reply.code) })
                    $snapshot.states = @($queries.ToArray())
                }
                if (!$parsed.supported) { $state.failure = 'job_format_unsupported'; throw 'capture_job_format_unsupported' }
            } finally {
                # Preserve only already-sanitized partial evidence, even if a later query failed.
                if ($null -ne $process -or $null -ne $snapshot) {
                    try { & $Ports.Save -Index $count -JobSnapshot $snapshot -ProcessSnapshot $process | Out-Null; $count++ }
                    catch { $state.failure = 'save_failed'; throw 'capture_save_failed' }
                }
            }
            $now = & $readClock
            $wait = [int][Math]::Min($IntervalMs, [Math]::Max(0, $state.deadline - $now))
            if ($wait -gt 0) {
                try { & $Ports.DelayMs $wait | Out-Null } catch { $state.failure = 'delay_failed'; throw 'capture_delay_failed' }
                if ((& $readClock) -le $now) { $state.failure = 'clock_invalid'; throw 'capture_clock_stalled' }
            }
        }
        $finished = & $readClock
    } catch {
        if ($null -eq $state.failure) { $state.failure = 'capture_failed' }
        $finished = $state.last
    }
    return [pscustomobject]@{ schema = 1; runLabel = $Run; expectedUid = $AppUid; expectedPid = $ExpectedPid;
        sampleCount = $count; maxSamples = $MaxSamples; durationMs = $DurationMs;
        startedAtMs = $start; finishedAtMs = $finished; processStartIdentity = 'not_collected';
        completed = ($null -eq $state.failure); reason = $(if ($null -eq $state.failure) { 'window_complete' } else { $state.failure }) }
}

Export-ModuleMember -Function Invoke-ProbeCaptureWindow
