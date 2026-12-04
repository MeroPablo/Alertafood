Set-StrictMode -Version Latest

function ConvertFrom-ProbeJobDump {
    param([Parameter(Mandatory)][string]$Dump,
          [Parameter(Mandatory)][int]$AppUid)
    if ($AppUid -lt 10000 -or $AppUid -ge 100000) { throw 'Solo UID de app del usuario 0.' }
    $package = 'com.example.alertafood'
    $service = "$package/androidx.work.impl.background.systemjob.SystemJobService"
    $uidToken = 'u0a' + ($AppUid - 10000)
    $lines = $Dump -split '\r?\n'
    $start = -1
    $declared = 0
    $indent = 0
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^(\s*)Registered (\d+) jobs:\s*$') {
            $start = $i + 1; $indent = $Matches[1].Length; $declared = [int]$Matches[2]
            break
        }
    }
    $jobs = [Collections.Generic.List[object]]::new()
    if ($start -lt 0) {
        return [pscustomobject]@{ supported = $false; reason = 'registered_section_missing'; jobs = @() }
    }
    $groups = [Collections.Generic.List[object]]::new()
    $current = $null
    for ($i = $start; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        if ($line.Trim().Length -eq 0) { continue }
        $leading = $line.Length - $line.TrimStart().Length
        if ($leading -le $indent) { break }
        if ($line -match '^\s+JOB #([^/\s:]+)/(-?\d+):') {
            if ($null -ne $current) { $groups.Add($current) }
            $current = @{ uidToken = $Matches[1]; jobId = [int]$Matches[2]; lines = [Collections.Generic.List[string]]::new() }
        }
        if ($null -ne $current) { $current.lines.Add($line) }
    }
    if ($null -ne $current) { $groups.Add($current) }
    $incomplete = ($groups.Count -ne $declared)
    foreach ($group in $groups) {
        if ($group.uidToken -ne $uidToken -and $group.uidToken -ne "$AppUid") { continue }
        $body = $group.lines -join "`n"
        # Exigir a la vez UID, source package y servicio exactos. No guardar el dump.
        if ($body -notmatch '(?m)^\s*Source: uid=(\S+) user=0 pkg=com\.example\.alertafood\s*$') {
            $incomplete = $true; continue
        }
        $sourceUid = $Matches[1]
        if ($sourceUid -ne $uidToken -and $sourceUid -ne "$AppUid") { $incomplete = $true; continue }
        if ($body -notmatch ('(?m)^\s*Service: ' + [regex]::Escape($service) + '\s*$')) {
            $incomplete = $true; continue
        }
        $constraints = @{}
        foreach ($kind in @('Required', 'Satisfied', 'Unsatisfied')) {
            if ($body -match ('(?m)^\s*' + $kind + ' constraints:([^\r\n]*)$')) {
                $value = $Matches[1].Trim()
                # Lista CERRADA de tokens AOSP API33, no cualquier palabra.
                $known = @('CHARGING', 'BATTERY_NOT_LOW', 'STORAGE_NOT_LOW',
                    'TIMING_DELAY', 'DEADLINE', 'IDLE', 'CONNECTIVITY',
                    'CONTENT_TRIGGER', 'DEVICE_NOT_DOZING', 'BACKGROUND_NOT_RESTRICTED',
                    'PREFETCH', 'TARE_WEALTH', 'WITHIN_QUOTA')
                $tokens = @($value -split '\s+' | Where-Object { $_ })
                $invalid = @($tokens | Where-Object { $_ -cnotin $known -and $_ -cnotmatch '^\[0x[0-9a-f]{1,8}\]$' })
                if ($invalid.Count -eq 0) {
                    $constraints[$kind.ToLowerInvariant()] = $value
                } else { $incomplete = $true }
            } else { $incomplete = $true }
        }
        $jobs.Add([pscustomobject]@{ jobId = $group.jobId; uid = $AppUid;
            service = $service; association = 'package_only'; constraints = $constraints })
    }
    return [pscustomobject]@{ supported = !$incomplete;
        reason = $(if ($incomplete) { 'partial_or_unrecognized_format' } else { 'parsed' });
        jobs = @($jobs.ToArray()) }
}

function ConvertFrom-ProbeJobState {
    param([AllowEmptyString()][string]$Text, [int]$ExitCode)
    if ($ExitCode -ne 0) {
        return [pscustomobject]@{ status = 'query_failed_or_job_disappeared'; flags = @() }
    }
    $flags = @($Text.Trim() -split '\s+' | Where-Object { $_ })
    $allowed = @('pending', 'active', 'user-stopped', 'source-user-stopped', 'backing-up', 'no-component', 'ready', 'waiting')
    if ($flags.Count -eq 0 -or @($flags | Where-Object { $_ -notin $allowed }).Count -gt 0) {
        return [pscustomobject]@{ status = 'unrecognized'; flags = @() }
    }
    return [pscustomobject]@{ status = 'parsed'; flags = $flags }
}

Export-ModuleMember -Function ConvertFrom-ProbeJobDump, ConvertFrom-ProbeJobState
