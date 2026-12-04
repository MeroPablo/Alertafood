# Preparar y probar offline antes de autorizar otra ejecución. Sin Execute: no IO.
[CmdletBinding()]
param([switch]$Execute, [string]$Device, [string]$Run,
      [string]$ProbeApk, [string]$ProbeHash,
      [string]$NormalApk, [string]$NormalHash, [string]$OutputDirectory,
      [ValidateRange(30, 240)][int]$ArmWaitSeconds = 120,
      [ValidateRange(120, 240)][int]$ObserveSeconds = 150,
      [string]$AdbPath = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe")
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
if (!$Execute) {
    Write-Output 'PREPARADO: no ADB, archivos ni instalación. Requiere autorización nueva de ejecución.'
    return
}
if ($Device -notmatch '^[A-Za-z0-9][A-Za-z0-9._:-]{0,127}$' -or $Device.Contains("`n") -or
    $Run -notmatch '^f2_09_probe_[1-9][0-9]{12,19}$' -or $Run.Contains("`n") -or
    $ProbeHash -notmatch '^[0-9A-Fa-f]{64}$' -or $NormalHash -notmatch '^[0-9A-Fa-f]{64}$' -or
    [string]::IsNullOrWhiteSpace($OutputDirectory)) { throw 'Parámetros no válidos.' }
foreach ($path in @($AdbPath, $ProbeApk, $NormalApk)) {
    if ([string]::IsNullOrWhiteSpace($path) -or !(Test-Path -LiteralPath $path -PathType Leaf)) { throw 'Archivo requerido no disponible.' }
}
foreach ($apk in @($ProbeApk, $NormalApk)) {
    if ([IO.Path]::GetExtension($apk) -ine '.apk') { throw 'Se requiere un APK previamente inspeccionado.' }
}
$ProbeApk = (Resolve-Path -LiteralPath $ProbeApk).Path
$NormalApk = (Resolve-Path -LiteralPath $NormalApk).Path
if ((Get-FileHash -LiteralPath $ProbeApk -Algorithm SHA256).Hash -ne $ProbeHash -or
    (Get-FileHash -LiteralPath $NormalApk -Algorithm SHA256).Hash -ne $NormalHash) { throw 'Hash de APK no coincide.' }
$runFile = Join-Path (Split-Path $ProbeApk -Parent) 'run.txt'
if (!(Test-Path -LiteralPath $runFile) -or
    (Get-Content -LiteralPath $runFile -Raw).Trim() -cne $Run) { throw 'Run no coincide con artefacto conservado.' }
$destination = [IO.Path]::GetFullPath($OutputDirectory)
if (Test-Path -LiteralPath $destination) { throw 'Salida existente: no sobrescribir.' }
New-Item -ItemType Directory -Path $destination -ErrorAction Stop | Out-Null
Import-Module (Join-Path $PSScriptRoot 'MinimalProbeControl.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'BoundedProcess.psm1') -Force
$package = 'com.example.alertafood'
$uiPath = "/data/local/tmp/${Run}_minimal_ui.xml"
$runtime = @{ round = 0; uiCreated = $false; clock = [Diagnostics.Stopwatch]::StartNew() }

function Invoke-ControlProcess {
    param([string]$Executable, [string[]]$Arguments, [int]$TimeoutMs = 30000)
    return Invoke-ProbeBoundedProcess -Executable $Executable -Arguments $Arguments -TimeoutMs $TimeoutMs
}
function Read-ControlAdb {
    param([string[]]$Arguments, [int]$TimeoutMs = 30000)
    return Invoke-ControlProcess -Executable $AdbPath -Arguments (@('-s', $Device) + $Arguments) -TimeoutMs $TimeoutMs
}
function Assert-ControlReply {
    param($Reply)
    if ($Reply.PSObject.Properties['failureCode'] -and $Reply.failureCode -in @('process_timeout', 'stream_timeout')) {
        $failure = [TimeoutException]::new('native_query_or_action_timeout')
        $failure.Data['probeFailureCode'] = $Reply.failureCode
        throw $failure
    }
    if ($Reply.code -ne 0) {
        $failure = [InvalidOperationException]::new('native_query_or_action_failed')
        if ($Reply.PSObject.Properties['failureCode'] -and $Reply.failureCode -in @('process_start_failed', 'process_io_failed', 'process_exit_nonzero')) {
            $failure.Data['probeFailureCode'] = $Reply.failureCode
        }
        throw $failure
    }
}
function Assert-ControlConnection {
    $reply = Read-ControlAdb -Arguments @('get-state')
    Assert-ControlReply $reply
    if ($reply.text.Trim() -cne 'device') { throw [InvalidOperationException]::new('device_not_ready') }
}
function Test-ControlArtifacts {
    foreach ($name in @("${Run}_minimal.json", "${Run}.db", "${Run}_first.json", "${Run}_second.json")) {
        $reply = Read-ControlAdb -Arguments @('shell', 'run-as', $package, 'test', '-e', "databases/$name")
        if ($reply.code -eq 0) { return $true }
        if ($reply.code -ne 1) { Assert-ControlReply $reply }
    }
    return $false
}
function Read-ControlMarker {
    $reply = Read-ControlAdb -Arguments @('shell', 'run-as', $package, 'cat', "databases/${Run}_minimal.json")
    Assert-ControlReply $reply
    $marker = $reply.text | ConvertFrom-Json
    if ($marker.input.run -cne $Run -or $marker.input.stage -cne 'first') { throw 'Marcador ajeno rechazado.' }
    return $marker
}
function Get-ControlBootstrapFiles {
    param([string]$Text, [string]$OwnRun)
    $pattern = '^' + [regex]::Escape($OwnRun) + '_(native|bootstrap)_[1-9][0-9]*_[a-f0-9]{32}_[1-9][0-9]{0,2}_[A-Za-z_]+\.json$'
    $names = @($Text -split '\r?\n' | Where-Object { $_ -cmatch $pattern } | Sort-Object -Unique)
    if ($names.Count -gt 512) { throw 'Demasiados eventos propios; conservar evidencia sin ampliar la recogida.' }
    return $names
}
function Write-ControlJson {
    param([string]$File, [string]$Json)
    $stream = [IO.File]::Open($File, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write)
    try { $bytes = [Text.Encoding]::UTF8.GetBytes($Json); $stream.Write($bytes, 0, $bytes.Length) }
    finally { $stream.Dispose() }
}
$ports = @{
    AssertFresh = {
        Assert-ControlConnection
        if (Test-ControlArtifacts) { throw 'Run ya utilizado; no instalar ni rearmar.' }
        $files = Read-ControlAdb -Arguments @('shell', 'run-as', $package, 'ls', 'code_cache/f2_09_diagnostics')
        if ($files.code -notin @(0, 1)) { throw 'No se pudo comprobar diagnóstico previo.' }
        if ($files.code -eq 0 -and $files.text -match ([regex]::Escape($Run) + '_')) { throw 'Diagnóstico previo del run; no reutilizar.' }
        $bootstrap = Read-ControlAdb -Arguments @('shell', 'run-as', $package, 'ls', 'code_cache/f2_09_native')
        if ($bootstrap.code -notin @(0, 1)) { throw 'No se pudo comprobar diagnóstico nativo previo.' }
        if ($bootstrap.code -eq 0 -and $bootstrap.text -match ([regex]::Escape($Run) + '_')) { throw 'Bootstrap previo del run; no reutilizar.' }
    }
    InstallProbe = {
        Assert-ControlReply (Read-ControlAdb -Arguments @('install', '-r', '-t', $ProbeApk) -TimeoutMs 90000)
    }
    OpenProbe = {
        Assert-ControlReply (Read-ControlAdb -Arguments @('shell', 'am', 'start', '-W', '-n', "$package/.MainActivity"))
    }
    IsArmed = {
        Assert-ControlConnection
        $files = Read-ControlAdb -Arguments @('shell', 'run-as', $package, 'ls', 'code_cache/f2_09_diagnostics')
        if ($files.code -eq 1) { return $false }
        Assert-ControlReply $files
        return [bool]($files.text -match ('(?m)^' + [regex]::Escape($Run) + '_first_controller_[0-9]+_[0-9]+_armed\.json\r?$'))
    }
    HasArtifacts = { Assert-ControlConnection; return [bool](Test-ControlArtifacts) }
    SendHome = {
        $runtime.Remove('expectedPid')
        $marker = Read-ControlMarker
        $origin = $marker.originProcessId
        if ($marker.state -cne 'armed' -or ($origin -isnot [int] -and $origin -isnot [long]) -or $origin -le 0 -or $origin -gt [int]::MaxValue) {
            throw [InvalidOperationException]::new('armed_process_identity_invalid')
        }
        $runtime.expectedPid = [int]$origin
        $homeReply = Read-ControlAdb -Arguments @('shell', 'input', 'keyevent', 'KEYCODE_HOME')
        Assert-ControlReply $homeReply
    }
    Observe = {
        param([int]$WindowMs)
        if (!$runtime.ContainsKey('expectedPid') -or $runtime.expectedPid -isnot [int] -or $runtime.expectedPid -le 0) {
            throw [InvalidOperationException]::new('armed_process_identity_missing')
        }
        # Arranca DESPUÉS de confirmar armado y enviar HOME, nunca antes del botón.
        $capturePath = Join-Path $PSScriptRoot 'Capture-JobSnapshot.ps1'
        $nativeFolder = Join-Path $destination 'native-observation'
        $seconds = [int][Math]::Ceiling($WindowMs / 1000.0)
        $reply = Invoke-ControlProcess -Executable 'powershell.exe' -TimeoutMs ($WindowMs + 60000) -Arguments @(
            '-NoProfile', '-NonInteractive', '-File', $capturePath, '-Execute',
            '-Device', $Device, '-Run', $Run, '-DurationSeconds', "$seconds",
            '-IntervalSeconds', '10', '-ExpectedPid', "$($runtime.expectedPid)", '-OutputDirectory', $nativeFolder, '-AdbPath', $AdbPath)
        Assert-ControlReply $reply
    }
    Collect = {
        Assert-ControlConnection
        $runtime.round++
        $folder = Join-Path $destination ('collection-{0:D2}' -f $runtime.round)
        New-Item -ItemType Directory -Path $folder -ErrorAction Stop | Out-Null
        $present = 0
        foreach ($name in @("${Run}_minimal.json", "${Run}_first.json", "${Run}_second.json")) {
            $reply = Read-ControlAdb -Arguments @('shell', 'run-as', $package, 'cat', "databases/$name")
            if ($reply.code -eq 0) {
                Write-ControlJson -File (Join-Path $folder $name) -Json $reply.text
                if ($name -ne "${Run}_minimal.json") { $present++ }
            } elseif ($reply.code -ne 1) { Assert-ControlReply $reply }
        }
        $files = Read-ControlAdb -Arguments @('shell', 'run-as', $package, 'ls', 'code_cache/f2_09_diagnostics')
        if ($files.code -eq 0) {
            foreach ($name in @($files.text -split '\r?\n' | Where-Object { $_ -match ('^' + [regex]::Escape($Run) + '_(first|second)_(worker|controller)_[0-9]+_[0-9]+_[A-Za-z]+\.json$') })) {
                $reply = Read-ControlAdb -Arguments @('shell', 'run-as', $package, 'cat', "code_cache/f2_09_diagnostics/$name")
                Assert-ControlReply $reply
                Write-ControlJson -File (Join-Path $folder $name) -Json $reply.text
            }
        } elseif ($files.code -ne 1) { Assert-ControlReply $files }
        $bootstrap = Read-ControlAdb -Arguments @('shell', 'run-as', $package, 'ls', 'code_cache/f2_09_native')
        if ($bootstrap.code -eq 0) {
            foreach ($name in @(Get-ControlBootstrapFiles -Text $bootstrap.text -OwnRun $Run)) {
                $reply = Read-ControlAdb -Arguments @('shell', 'run-as', $package, 'cat', "code_cache/f2_09_native/$name")
                Assert-ControlReply $reply
                Write-ControlJson -File (Join-Path $folder $name) -Json $reply.text
            }
        } elseif ($bootstrap.code -ne 1) { Assert-ControlReply $bootstrap }
        return [bool]($present -eq 2) # Solo presencia; no significa posted/observed.
    }
    ReadCleanupUi = {
        $activity = Read-ControlAdb -Arguments @('shell', 'dumpsys', 'activity', 'activities')
        Assert-ControlReply $activity
        $resumed = (($activity.text -split '\r?\n' | Select-String 'topResumedActivity|ResumedActivity|Resumed:') -join "`n")
        if ($resumed -notmatch 'com\.example\.alertafood/') { throw 'Vista propia no resumed.' }
        $runtime.uiCreated = $true
        Assert-ControlReply (Read-ControlAdb -Arguments @('shell', 'uiautomator', 'dump', '--compressed', $uiPath))
        $reply = Read-ControlAdb -Arguments @('shell', 'cat', $uiPath)
        Assert-ControlReply $reply
        return [string]$reply.text # Solo memoria; nunca archivo UI en el PC.
    }
    TapCleanup = {
        param([int]$X, [int]$Y)
        Assert-ControlReply (Read-ControlAdb -Arguments @('shell', 'input', 'tap', "$X", "$Y"))
    }
    IsCleaned = {
        Assert-ControlConnection
        $marker = Read-ControlMarker
        if ($marker.state -cne 'cleaned') { return $false }
        $notice = Read-ControlAdb -Arguments @('shell', 'dumpsys', 'notification')
        Assert-ControlReply $notice
        $own = @($notice.text -split '\r?\n' | Where-Object { $_ -match [regex]::Escape($Run) })
        return [bool](($own -join "`n") -notmatch 'NotificationRecord')
    }
    RemoveTempUi = {
        if ($runtime.uiCreated) { Assert-ControlReply (Read-ControlAdb -Arguments @('shell', 'rm', '-f', $uiPath)) }
    }
    RestoreNormal = {
        if ((Get-FileHash -LiteralPath $NormalApk -Algorithm SHA256).Hash -ne $NormalHash) { throw 'Hash normal cambió; no instalar.' }
        Assert-ControlReply (Read-ControlAdb -Arguments @('install', '-r', '-t', $NormalApk) -TimeoutMs 90000)
        Assert-ControlReply (Read-ControlAdb -Arguments @('shell', 'am', 'start', '-W', '-n', "$package/.MainActivity"))
    }
    ConfirmNormal = {
        $activity = Read-ControlAdb -Arguments @('shell', 'dumpsys', 'activity', 'activities')
        Assert-ControlReply $activity
        $resumed = (($activity.text -split '\r?\n' | Select-String 'topResumedActivity|ResumedActivity|Resumed:') -join "`n")
        return [bool]($resumed -match 'com\.example\.alertafood/')
    }
    ClockMs = { return [long]$runtime.clock.ElapsedMilliseconds }
    DelayMs = { param([int]$Milliseconds) Start-Sleep -Milliseconds $Milliseconds }
}
Write-Output 'Cuando aparezca la pantalla de prueba, pulsa Armar prueba aislada; no abras otras vistas.'
$outcome = Invoke-MinimalProbeControl -Ports $ports -ArmTimeoutMs ($ArmWaitSeconds * 1000) -ObserveMs ($ObserveSeconds * 1000)
Write-ControlJson -File (Join-Path $destination 'outcome.json') -Json ($outcome | ConvertTo-Json -Depth 8)
$outcome | Select-Object armed, observationCompleted, resultsPresentBeforeReopen, cleanupNeeded, cleanupConfirmed, normalRestored, failureStage
if ($outcome.failureStage -or @($outcome.events | Where-Object { $_.PSObject.Properties['status'] -and $_.status -eq 'failed' }).Count -gt 0 -or
    ($outcome.installAttempted -and !$outcome.normalRestored) -or
    ($outcome.cleanupNeeded -and !$outcome.cleanupConfirmed)) { throw 'Ensayo no completo; revisar códigos de outcome, sin declarar aprobación.' }
