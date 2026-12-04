Set-StrictMode -Version Latest

function Read-MinimalControlBool {
    param([scriptblock]$Action)
    $value = & $Action
    if ($value -isnot [bool]) { throw [InvalidOperationException]::new('control_boolean_required') }
    return $value
}

function Get-MinimalProbeCleanupButton {
    param([Parameter(Mandatory)][string]$Xml)
    $settings = [Xml.XmlReaderSettings]::new()
    $settings.DtdProcessing = [Xml.DtdProcessing]::Prohibit
    $settings.XmlResolver = $null
    $reader = [Xml.XmlReader]::Create([IO.StringReader]::new($Xml), $settings)
    $document = [Xml.XmlDocument]::new()
    $document.XmlResolver = $null
    try { $document.Load($reader) } finally { $reader.Dispose() }
    $nodes = @($document.SelectNodes('//node') | Where-Object {
        $_.GetAttribute('package') -ceq 'com.example.alertafood' -and
        $_.GetAttribute('enabled') -ceq 'true' -and
        ($_.GetAttribute('text') -ceq 'Verificar y limpiar prueba' -or
         $_.GetAttribute('content-desc') -ceq 'Verificar y limpiar prueba')
    })
    if ($nodes.Count -ne 1) { throw [InvalidOperationException]::new('cleanup_button_not_unique') }
    $bounds = $nodes[0].GetAttribute('bounds')
    if ($bounds -notmatch '^\[(\d{1,5}),(\d{1,5})\]\[(\d{1,5}),(\d{1,5})\]$') {
        throw [FormatException]::new('cleanup_bounds_invalid')
    }
    $left = [int]$Matches[1]; $top = [int]$Matches[2]
    $right = [int]$Matches[3]; $bottom = [int]$Matches[4]
    if ($right -le $left -or $bottom -le $top -or $right -gt 16384 -or $bottom -gt 16384) {
        throw [FormatException]::new('cleanup_bounds_invalid')
    }
    return [pscustomobject]@{ x = [int](($left + $right) / 2); y = [int](($top + $bottom) / 2) }
}

# Fixed phase labels supplied only by this module; never record action output/errors.
function Get-MinimalFailureCode {
    param([Exception]$Failure)
    $code = $Failure.Data['probeFailureCode']
    if ($code -is [string] -and $code -cin @('process_timeout', 'stream_timeout', 'process_start_failed', 'process_io_failed', 'process_exit_nonzero')) { return $code }
    if ($Failure -is [TimeoutException]) { return 'operation_timeout' }
    return 'technical_error'
}

function Invoke-MinimalTimedPort {
    param([string]$Stage, [scriptblock]$Action, [hashtable]$Ports,
          [Collections.Generic.List[object]]$Events)
    $begin = $null; $utcBegin = $null
    try { $begin = [long](& ($Ports.ClockMs)); $utcBegin = [DateTime]::UtcNow.ToString('o') } catch { }
    try { & $Action } finally {
        # Timing is best effort and must never prevent the recovery action itself.
        try {
            $Events.Add([pscustomobject]@{ stage = $Stage; status = 'timing';
                startAtMs = $begin; endAtMs = [long](& ($Ports.ClockMs));
                hostStartUtc = $utcBegin; hostEndUtc = [DateTime]::UtcNow.ToString('o') })
        } catch { }
    }
}

function Invoke-MinimalProbeControl {
    param([Parameter(Mandatory)][hashtable]$Ports,
          [ValidateRange(1, 240000)][int]$ArmTimeoutMs = 120000,
          [ValidateRange(1, 240000)][int]$ObserveMs = 150000,
          [ValidateRange(1, 30000)][int]$CleanupTimeoutMs = 20000,
          [ValidateRange(1, 30000)][int]$PollMs = 1000)
    $required = @('AssertFresh', 'InstallProbe', 'OpenProbe', 'IsArmed',
        'HasArtifacts', 'SendHome', 'Observe', 'Collect', 'ReadCleanupUi',
        'TapCleanup', 'IsCleaned', 'RemoveTempUi', 'RestoreNormal',
        'ConfirmNormal', 'ClockMs', 'DelayMs')
    foreach ($key in $required) {
        if (!$Ports.ContainsKey($key) -or $Ports[$key] -isnot [scriptblock]) {
            throw [ArgumentException]::new('missing_control_port')
        }
    }
    $events = [Collections.Generic.List[object]]::new()
    $result = [ordered]@{ schema = 2; installAttempted = $false; probeInstalled = $false;
        armed = $false; observationStarted = $false; observationCompleted = $false;
        resultsPresentBeforeReopen = $false; cleanupNeeded = $false;
        cleanupConfirmed = $false; normalRestored = $false;
        backgroundVerified = $false; failureStage = $null; failureCode = 'none'; events = @() }
    $stage = 'preflight'
    $observeStarted = 0L
    try {
        & ($Ports.AssertFresh) | Out-Null
        $stage = 'install_probe'; $result.installAttempted = $true
        & ($Ports.InstallProbe) | Out-Null
        $result.probeInstalled = $true
        $stage = 'open_probe'; & ($Ports.OpenProbe) | Out-Null
        $stage = 'wait_arm'; $start = [long](& ($Ports.ClockMs))
        do {
            if (Read-MinimalControlBool -Action $Ports.IsArmed) { $result.armed = $true; break }
            & ($Ports.DelayMs) $PollMs | Out-Null
        } while (([long](& ($Ports.ClockMs)) - $start) -lt $ArmTimeoutMs)
        if (!$result.armed) { throw [TimeoutException]::new('arm_not_confirmed') }
        $events.Add([pscustomobject]@{ stage = 'arm_confirmed'; atMs = [long](& ($Ports.ClockMs)) })
        $stage = 'send_home'
        # No variable $home/$HOME: es automática, ReadOnly y no distingue caso.
        & ($Ports.SendHome) | Out-Null
        $stage = 'observe'; $observeStarted = [long](& ($Ports.ClockMs))
        $result.observationStarted = $true
        $events.Add([pscustomobject]@{ stage = 'observation_started'; atMs = $observeStarted })
        Invoke-MinimalTimedPort -Stage 'observe' -Ports $Ports -Events $events -Action { & ($Ports.Observe) $ObserveMs } | Out-Null
        if (([long](& ($Ports.ClockMs)) - $observeStarted) -lt $ObserveMs) {
            throw [InvalidOperationException]::new('observation_returned_early')
        }
        $result.observationCompleted = $true
        $stage = 'collect_before_reopen'
        $result.resultsPresentBeforeReopen = Invoke-MinimalTimedPort -Stage $stage -Ports $Ports -Events $events -Action { Read-MinimalControlBool -Action $Ports.Collect }
        if (!$result.resultsPresentBeforeReopen) {
            $result.failureCode = 'results_missing'
            throw [InvalidOperationException]::new('results_not_present_before_reopen')
        }
    } catch {
        $result.failureStage = $stage
        if ($result.failureCode -eq 'none') {
            $result.failureCode = Get-MinimalFailureCode -Failure $_.Exception
        }
        $errorType = $_.Exception.GetType().Name
        $events.Add([pscustomobject]@{ stage = $stage; status = 'failed'; errorType = $errorType; failureCode = $result.failureCode })
        # Nunca guardar Message, stack, XML ni respuesta ADB arbitraria.
    } finally {
        if ($result.installAttempted) {
            $cleanupStage = 'check_cleanup_needed'
            try {
                $result.cleanupNeeded = $result.armed -or (Read-MinimalControlBool -Action $Ports.HasArtifacts)
                if ($result.cleanupNeeded) {
                    # Incluso si falla la captura, recoger antes de abrir la UI.
                    if ($result.failureStage) {
                        $cleanupStage = 'collect_after_failure'
                        try { Invoke-MinimalTimedPort -Stage $cleanupStage -Ports $Ports -Events $events -Action $Ports.Collect | Out-Null } catch {
                            $events.Add([pscustomobject]@{ stage = $cleanupStage; status = 'failed'; errorType = $_.Exception.GetType().Name;
                                failureCode = (Get-MinimalFailureCode -Failure $_.Exception) })
                        }
                    }
                    $cleanupStage = 'open_cleanup'; Invoke-MinimalTimedPort -Stage $cleanupStage -Ports $Ports -Events $events -Action $Ports.OpenProbe | Out-Null
                    $cleanupStage = 'read_cleanup_ui'; $uiXml = [string](Invoke-MinimalTimedPort -Stage $cleanupStage -Ports $Ports -Events $events -Action $Ports.ReadCleanupUi)
                    $button = Get-MinimalProbeCleanupButton -Xml $uiXml
                    $cleanupStage = 'tap_cleanup'; & ($Ports.TapCleanup) $button.x $button.y | Out-Null
                    $cleanupStage = 'confirm_cleanup'; $start = [long](& ($Ports.ClockMs))
                    do {
                        if (Read-MinimalControlBool -Action $Ports.IsCleaned) { $result.cleanupConfirmed = $true; break }
                        & ($Ports.DelayMs) $PollMs | Out-Null
                    } while (([long](& ($Ports.ClockMs)) - $start) -lt $CleanupTimeoutMs)
                    if (!$result.cleanupConfirmed) { throw [TimeoutException]::new('cleanup_not_confirmed') }
                    $cleanupStage = 'collect_after_cleanup'; Invoke-MinimalTimedPort -Stage $cleanupStage -Ports $Ports -Events $events -Action $Ports.Collect | Out-Null
                }
            } catch {
                $events.Add([pscustomobject]@{ stage = $cleanupStage; status = 'failed'; errorType = $_.Exception.GetType().Name;
                    failureCode = (Get-MinimalFailureCode -Failure $_.Exception) })
            }
            try { & ($Ports.RemoveTempUi) | Out-Null } catch {
                $events.Add([pscustomobject]@{ stage = 'remove_temp_ui'; status = 'failed'; errorType = $_.Exception.GetType().Name;
                    failureCode = (Get-MinimalFailureCode -Failure $_.Exception) })
            }
        }
        if ($result.installAttempted) {
            try {
                Invoke-MinimalTimedPort -Stage 'restore_normal' -Ports $Ports -Events $events -Action $Ports.RestoreNormal | Out-Null
                $result.normalRestored = Read-MinimalControlBool -Action $Ports.ConfirmNormal
                if (!$result.normalRestored) { throw [InvalidOperationException]::new('normal_not_confirmed') }
            } catch {
                $events.Add([pscustomobject]@{ stage = 'restore_normal'; status = 'failed'; errorType = $_.Exception.GetType().Name;
                    failureCode = (Get-MinimalFailureCode -Failure $_.Exception) })
            }
        }
    }
    $result.events = @($events.ToArray())
    if ($result.failureCode -eq 'none' -and @($result.events | Where-Object { $_.PSObject.Properties['status'] -and $_.status -eq 'failed' }).Count -gt 0) {
        $result.failureCode = 'recovery_failed'
    }
    return [pscustomobject]$result
}

Export-ModuleMember -Function Get-MinimalProbeCleanupButton, Invoke-MinimalProbeControl
